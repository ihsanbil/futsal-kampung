// Pembuat video MP4 (H.264 + AAC) untuk cuplikan gol yang dibagikan. Dibungkus sebagai kelas Godot "PerekamVideo"
// lewat antarmuka C GDExtension, jadi tidak perlu godot-cpp. Dibangun oleh native/bangun.sh, dipakai scripts/cuplikan.gd.
//   mulai(lebar, tinggi, fps, kbps) -> bool     bingkai(rgba: PackedByteArray) -> bool
//   suara(pcm: PackedVector2Array, detik, keras) -> bool   (44100 Hz, dicampur ke jalur suara)
//   selesai() -> PackedByteArray                isi berkas .mp4, kosong bila gagal
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <new>
#include <string>
#include <vector>

#include "codec_api.h"
#include "gdextension_interface.h"
extern "C" {
#include "cmnMemory.h"
#include "voAAC.h"
}

typedef std::vector<uint8_t> Bait;
static const int HZ = 44100;

// ------------------------------------------------------------------ kotak MP4
static void u8(Bait &b, int v) { b.push_back((uint8_t)v); }
static void u16(Bait &b, int v) { u8(b, v >> 8); u8(b, v); }
static void u32(Bait &b, uint32_t v) { u16(b, v >> 16); u16(b, v & 0xffff); }
static void teks(Bait &b, const char *t) { while (*t) u8(b, *t++); }
static void nol(Bait &b, int n) { b.insert(b.end(), n, 0); }
struct Kotak {      // ukuran diisi saat kotaknya ditutup
	Bait &b;
	size_t di;
	Kotak(Bait &x, const char *nama) : b(x), di(x.size()) { u32(b, 0); teks(b, nama); }
	~Kotak() {
		uint32_t n = (uint32_t)(b.size() - di);
		for (int i = 0; i < 4; i++) b[di + i] = (uint8_t)(n >> (24 - 8 * i));
	}
};
static void matriks(Bait &b) {
	const uint32_t m[9] = { 0x10000, 0, 0, 0, 0x10000, 0, 0, 0, 0x40000000 };
	for (uint32_t x : m) u32(b, x);
}

struct Perekam {
	ISVCEncoder *enc = nullptr;
	int w = 0, h = 0, fps = 30;
	Bait yuv, sps, pps, video;
	std::vector<uint32_t> ukuran;      // tiap bingkai
	std::vector<uint32_t> kunci;       // nomor bingkai kunci, mulai 1
	std::vector<float> campur;         // suara stereo
	std::vector<uint32_t> ukuran_a;
	Bait aac;

	~Perekam() { bersih(); }
	void bersih() {
		if (enc) { enc->Uninitialize(); WelsDestroySVCEncoder(enc); enc = nullptr; }
	}

	bool mulai(int lebar, int tinggi, int f, int kbps) {
		if (enc || lebar < 64 || tinggi < 64 || lebar > 4096 || tinggi > 4096 || (lebar | tinggi) & 1 || f < 1 || f > 60) return false;
		if (WelsCreateSVCEncoder(&enc) != 0 || !enc) return false;
		w = lebar; h = tinggi; fps = f;
		SEncParamExt p;
		enc->GetDefaultParams(&p);
		p.iUsageType = CAMERA_VIDEO_REAL_TIME;
		p.iPicWidth = w; p.iPicHeight = h;
		p.fMaxFrameRate = (float)fps;
		p.iTargetBitrate = kbps * 1000;
		p.iMaxBitrate = kbps * 1800;
		p.iRCMode = RC_BITRATE_MODE;
		p.bEnableFrameSkip = false;
		p.iMinQp = 12; p.iMaxQp = 36;
		p.uiIntraPeriod = fps * 2;
		p.eSpsPpsIdStrategy = CONSTANT_ID;
		p.iEntropyCodingModeFlag = 1;
		p.iComplexityMode = MEDIUM_COMPLEXITY;
		p.iMultipleThreadIdc = 0;      // sebanyak inti yang ada
		p.bEnableLongTermReference = false;
		p.bEnableSceneChangeDetect = true;
		p.bEnableBackgroundDetection = true;
		p.bEnableAdaptiveQuant = false;
		p.iSpatialLayerNum = 1; p.iTemporalLayerNum = 1;
		SSpatialLayerConfig &l = p.sSpatialLayers[0];
		l.iVideoWidth = w; l.iVideoHeight = h; l.fFrameRate = (float)fps;
		l.iSpatialBitrate = p.iTargetBitrate; l.iMaxSpatialBitrate = p.iMaxBitrate;
		l.uiProfileIdc = PRO_HIGH; l.uiLevelIdc = LEVEL_UNKNOWN;
		l.sSliceArgument.uiSliceMode = SM_FIXEDSLCNUM_SLICE;
		l.sSliceArgument.uiSliceNum = 4;
		l.bVideoSignalTypePresent = true; l.uiVideoFormat = VF_UNDEF; l.bFullRange = false;
		l.bColorDescriptionPresent = true; l.uiColorPrimaries = CP_BT709; l.uiTransferCharacteristics = TRC_BT709; l.uiColorMatrix = CM_BT709;
		int diam = WELS_LOG_QUIET;
		enc->SetOption(ENCODER_OPTION_TRACE_LEVEL, &diam);
		if (enc->InitializeExt(&p) != 0) { bersih(); return false; }
		int fmt = videoFormatI420;
		enc->SetOption(ENCODER_OPTION_DATAFORMAT, &fmt);
		yuv.assign((size_t)w * h * 3 / 2, 0);
		return true;
	}

	// BT.709 rentang terbatas; warna diratakan dari kotak 2 x 2
	void ke_yuv(const uint8_t *s) {
		uint8_t *Y = yuv.data(), *U = Y + w * h, *V = U + w * h / 4;
		for (int y = 0; y < h; y++) {
			const uint8_t *q = s + (size_t)y * w * 4;
			uint8_t *o = Y + (size_t)y * w;
			for (int x = 0; x < w; x++) o[x] = (uint8_t)((47 * q[x * 4] + 157 * q[x * 4 + 1] + 16 * q[x * 4 + 2] + 4224) >> 8);
		}
		for (int y = 0; y < h / 2; y++) {
			const uint8_t *a = s + (size_t)y * 2 * w * 4, *b = a + w * 4;
			uint8_t *u = U + (size_t)y * (w / 2), *v = V + (size_t)y * (w / 2);
			for (int x = 0; x < w / 2; x++) {
				int r = a[x * 8] + a[x * 8 + 4] + b[x * 8] + b[x * 8 + 4];
				int g = a[x * 8 + 1] + a[x * 8 + 5] + b[x * 8 + 1] + b[x * 8 + 5];
				int c = a[x * 8 + 2] + a[x * 8 + 6] + b[x * 8 + 2] + b[x * 8 + 6];
				u[x] = (uint8_t)((-26 * r - 87 * g + 113 * c + 131584) >> 10);
				v[x] = (uint8_t)((112 * r - 102 * g - 10 * c + 131584) >> 10);
			}
		}
	}

	bool bingkai(const uint8_t *rgba, int64_t n) {
		if (!enc || n != (int64_t)w * h * 4) return false;
		ke_yuv(rgba);
		SSourcePicture g;
		memset(&g, 0, sizeof g);
		g.iPicWidth = w; g.iPicHeight = h; g.iColorFormat = videoFormatI420;
		g.iStride[0] = w; g.iStride[1] = g.iStride[2] = w / 2;
		g.pData[0] = yuv.data(); g.pData[1] = g.pData[0] + w * h; g.pData[2] = g.pData[1] + w * h / 4;
		g.uiTimeStamp = (long long)ukuran.size() * 1000 / fps;
		SFrameBSInfo o;
		memset(&o, 0, sizeof o);
		if (enc->EncodeFrame(&g, &o) != cmResultSuccess || o.eFrameType == videoFrameTypeSkip) return false;
		size_t awal = video.size();
		for (int i = 0; i < o.iLayerNum; i++) {
			const SLayerBSInfo &l = o.sLayerInfo[i];
			const uint8_t *q = l.pBsBuf;
			for (int k = 0; k < l.iNalCount; k++) {
				int pj = l.pNalLengthInByte[k];
				int kepala = pj > 3 && q[2] == 1 ? 3 : 4;      // 00 00 01 atau 00 00 00 01
				const uint8_t *nal = q + kepala;
				int m = pj - kepala;
				q += pj;
				if (m < 1) continue;
				int jenis = nal[0] & 31;
				if (jenis == 7) { if (sps.empty()) sps.assign(nal, nal + m); continue; }
				if (jenis == 8) { if (pps.empty()) pps.assign(nal, nal + m); continue; }
				u32(video, (uint32_t)m);
				video.insert(video.end(), nal, nal + m);
			}
		}
		ukuran.push_back((uint32_t)(video.size() - awal));
		if (o.eFrameType == videoFrameTypeIDR) kunci.push_back((uint32_t)ukuran.size());
		return true;
	}

	bool suara(const float *pcm, int64_t n, double detik, double keras) {
		if (n < 0 || n > HZ * 120 || detik < 0.0 || detik > 120.0) return false;
		size_t di = (size_t)(detik * HZ) * 2;
		if (campur.size() < di + n * 2) campur.resize(di + n * 2, 0.0f);
		for (int64_t i = 0; i < n * 2; i++) campur[di + i] += pcm[i] * (float)keras;
		return true;
	}

	bool ke_aac() {
		size_t perlu = (size_t)((double)ukuran.size() / fps * HZ) * 2;
		campur.resize(perlu, 0.0f);
		size_t pudar = std::min(perlu / 2, (size_t)(HZ * 0.6));      // mengecil di ujung, tidak terpotong
		for (size_t i = 0; i < pudar; i++) {
			float k = (float)i / pudar;
			campur[perlu - 1 - i * 2] *= k; campur[perlu - 2 - i * 2] *= k;
		}
		std::vector<short> s(perlu);
		for (size_t i = 0; i < perlu; i++) s[i] = (short)lrintf(tanhf(campur[i]) * 32000.0f);      // tidak pecah saat bertumpuk
		VO_AUDIO_CODECAPI api;
		VO_MEM_OPERATOR mem = { cmnMemAlloc, cmnMemFree, cmnMemSet, cmnMemCopy, cmnMemCheck };
		VO_CODEC_INIT_USERDATA ud = { VO_IMF_USERMEMOPERATOR, &mem };
		VO_HANDLE t = nullptr;
		voGetAACEncAPI(&api);
		if (api.Init(&t, VO_AUDIO_CodingAAC, &ud) != VO_ERR_NONE) return false;
		AACENC_PARAM p;
		p.sampleRate = HZ; p.bitRate = 128000; p.nChannels = 2; p.adtsUsed = 0;
		bool ok = api.SetParam(t, VO_PID_AAC_ENCPARAM, &p) == VO_ERR_NONE;
		uint8_t out[8192];
		for (size_t di = 0; ok && di + 2048 <= perlu; di += 2048) {
			VO_CODECBUFFER in = {}, o = {};
			VO_AUDIO_OUTPUTINFO info = {};
			in.Buffer = (VO_PBYTE)(s.data() + di); in.Length = 4096;
			api.SetInputData(t, &in);
			o.Buffer = out; o.Length = sizeof out;
			ok = api.GetOutputData(t, &o, &info) == VO_ERR_NONE && o.Length > 0;
			if (ok) { aac.insert(aac.end(), out, out + o.Length); ukuran_a.push_back((uint32_t)o.Length); }
		}
		api.Uninit(t);
		return ok && !ukuran_a.empty();
	}

	void trek(Bait &b, bool vid, uint32_t lama_ms, const std::vector<uint32_t> &isi, const std::vector<uint32_t> &chunk, const std::vector<uint32_t> &per) {
		uint32_t skala = vid ? fps * 512 : HZ, tiap = vid ? 512 : 1024;
		Kotak trak(b, "trak");
		{
			Kotak k(b, "tkhd");
			u32(b, 3); u32(b, 0); u32(b, 0); u32(b, vid ? 1 : 2); u32(b, 0); u32(b, lama_ms);
			nol(b, 8); u16(b, 0); u16(b, 0); u16(b, vid ? 0 : 0x100); u16(b, 0); matriks(b);
			u32(b, vid ? (uint32_t)w << 16 : 0); u32(b, vid ? (uint32_t)h << 16 : 0);
		}
		Kotak mdia(b, "mdia");
		{ Kotak k(b, "mdhd"); u32(b, 0); u32(b, 0); u32(b, 0); u32(b, skala); u32(b, (uint32_t)isi.size() * tiap); u16(b, 0x55c4); u16(b, 0); }
		{ Kotak k(b, "hdlr"); u32(b, 0); u32(b, 0); teks(b, vid ? "vide" : "soun"); nol(b, 12); teks(b, vid ? "Video" : "Suara"); u8(b, 0); }
		Kotak minf(b, "minf");
		if (vid) { Kotak k(b, "vmhd"); u32(b, 1); nol(b, 8); }
		else { Kotak k(b, "smhd"); nol(b, 8); }
		{ Kotak k(b, "dinf"); Kotak d(b, "dref"); u32(b, 0); u32(b, 1); Kotak u(b, "url "); u32(b, 1); }
		Kotak stbl(b, "stbl");
		{
			Kotak k(b, "stsd");
			u32(b, 0); u32(b, 1);
			if (vid) {
				Kotak a(b, "avc1");
				nol(b, 6); u16(b, 1); nol(b, 16); u16(b, w); u16(b, h); u32(b, 0x480000); u32(b, 0x480000); u32(b, 0); u16(b, 1); nol(b, 32); u16(b, 24); u16(b, 0xffff);
				{
					Kotak c(b, "avcC");
					u8(b, 1); u8(b, sps[1]); u8(b, sps[2]); u8(b, sps[3]); u8(b, 0xff);
					u8(b, 0xe1); u16(b, (int)sps.size()); b.insert(b.end(), sps.begin(), sps.end());
					u8(b, 1); u16(b, (int)pps.size()); b.insert(b.end(), pps.begin(), pps.end());
					if (sps[1] == 100) { u8(b, 0xfd); u8(b, 0xf8); u8(b, 0xf8); u8(b, 0); }
				}
				Kotak c(b, "colr"); teks(b, "nclx"); u16(b, 1); u16(b, 1); u16(b, 1); u8(b, 0);
			} else {
				Kotak a(b, "mp4a");
				nol(b, 6); u16(b, 1); nol(b, 8); u16(b, 2); u16(b, 16); u32(b, 0); u32(b, (uint32_t)HZ << 16);
				Kotak e(b, "esds");
				u32(b, 0);
				u8(b, 3); u8(b, 25); u16(b, 2); u8(b, 0);
				u8(b, 4); u8(b, 17); u8(b, 0x40); u8(b, 0x15); u8(b, 0); u16(b, 6144); u32(b, 192000); u32(b, 128000);
				u8(b, 5); u8(b, 2); u8(b, 0x12); u8(b, 0x10);
				u8(b, 6); u8(b, 1); u8(b, 2);
			}
		}
		{ Kotak k(b, "stts"); u32(b, 0); u32(b, 1); u32(b, (uint32_t)isi.size()); u32(b, tiap); }
		if (vid) { Kotak k(b, "stss"); u32(b, 0); u32(b, (uint32_t)kunci.size()); for (uint32_t x : kunci) u32(b, x); }
		{
			Kotak k(b, "stsc");
			std::vector<uint32_t> c;
			for (size_t i = 0; i < per.size(); i++)
				if (i == 0 || per[i] != per[i - 1]) { c.push_back((uint32_t)i + 1); c.push_back(per[i]); c.push_back(1); }
			u32(b, 0); u32(b, (uint32_t)c.size() / 3);
			for (uint32_t x : c) u32(b, x);
		}
		{ Kotak k(b, "stsz"); u32(b, 0); u32(b, 0); u32(b, (uint32_t)isi.size()); for (uint32_t x : isi) u32(b, x); }
		{ Kotak k(b, "stco"); u32(b, 0); u32(b, (uint32_t)chunk.size()); for (uint32_t x : chunk) u32(b, x); }
	}

	Bait selesai() {
		Bait b;
		if (!enc || ukuran.empty() || kunci.empty() || sps.size() < 4 || pps.empty()) return b;
		bool ada_suara = !campur.empty() && ke_aac();
		// isi disusun per setengah detik: gambar lalu suaranya
		Bait isi;
		std::vector<uint32_t> cv, pv, ca, pa;
		size_t iv = 0, ia = 0, ov = 0, oa = 0;
		size_t langkah = std::max(1, fps / 2);
		while (iv < ukuran.size() || ada_suara && ia < ukuran_a.size()) {
			if (iv < ukuran.size()) {
				size_t n = std::min(langkah, ukuran.size() - iv), total = 0;
				for (size_t i = 0; i < n; i++) total += ukuran[iv + i];
				cv.push_back((uint32_t)isi.size()); pv.push_back((uint32_t)n);
				isi.insert(isi.end(), video.begin() + ov, video.begin() + ov + total);
				iv += n; ov += total;
			}
			if (ada_suara && ia < ukuran_a.size()) {
				size_t sampai = iv < ukuran.size() ? std::min(ukuran_a.size(), (size_t)((double)iv / fps * HZ / 1024) + 1) : ukuran_a.size(), total = 0;
				if (sampai > ia) {
					for (size_t i = ia; i < sampai; i++) total += ukuran_a[i];
					ca.push_back((uint32_t)isi.size()); pa.push_back((uint32_t)(sampai - ia));
					isi.insert(isi.end(), aac.begin() + oa, aac.begin() + oa + total);
					ia = sampai; oa += total;
				}
			}
		}
		{ Kotak k(b, "ftyp"); teks(b, "isom"); u32(b, 512); teks(b, "isomiso2avc1mp41"); }
		uint32_t lama = (uint32_t)(ukuran.size() * 1000 / fps);
		// moov di depan supaya langsung bisa diputar; ukurannya tidak bergantung pada alamat, jadi disusun dua kali
		for (int kali = 0; kali < 2; kali++) {
			Bait m;
			uint32_t geser = 0;
			if (kali == 1) geser = (uint32_t)(b.size() + ukur_moov) + 8;
			std::vector<uint32_t> gv = cv, ga = ca;
			for (uint32_t &x : gv) x += geser;
			for (uint32_t &x : ga) x += geser;
			{
				Kotak moov(m, "moov");
				{ Kotak k(m, "mvhd"); u32(m, 0); u32(m, 0); u32(m, 0); u32(m, 1000); u32(m, lama); u32(m, 0x10000); u16(m, 0x100); nol(m, 10); matriks(m); nol(m, 24); u32(m, ada_suara ? 3 : 2); }
				trek(m, true, lama, ukuran, gv, pv);
				if (ada_suara) trek(m, false, lama, ukuran_a, ga, pa);
			}
			ukur_moov = m.size();
			if (kali == 1) b.insert(b.end(), m.begin(), m.end());
		}
		u32(b, (uint32_t)isi.size() + 8); teks(b, "mdat");
		b.insert(b.end(), isi.begin(), isi.end());
		bersih();
		return b;
	}
	size_t ukur_moov = 0;
};

#ifdef UJI_SENDIRI
#else
// ------------------------------------------------------------------ jembatan ke Godot
static GDExtensionInterfaceGetProcAddress ambil;
static GDExtensionClassLibraryPtr pustaka;
template <class T> static T fungsi(const char *n) { return (T)ambil(n); }
#define FUNGSI(jenis, nama) ([]() { static auto f = fungsi<GDExtensionInterface##jenis>(nama); return f; }())

struct Nama {      // StringName hidup selama perlu
	alignas(8) uint8_t d[8];
	Nama(const char *t) { FUNGSI(StringNameNewWithLatin1Chars, "string_name_new_with_latin1_chars")(d, t, 1); }
};
struct Tulisan {
	alignas(8) uint8_t d[8];
	Tulisan(const char *t) { FUNGSI(StringNewWithUtf8Chars, "string_new_with_utf8_chars")(d, t); }
};
typedef struct { alignas(8) uint8_t d[24]; } Varian;
typedef struct { alignas(8) uint8_t d[16]; } Larik;

static void dari_varian(GDExtensionVariantType t, void *ke, const void *v) {
	FUNGSI(GetVariantToTypeConstructor, "get_variant_to_type_constructor")(t)(ke, (GDExtensionVariantPtr)v);
}
static void ke_varian(GDExtensionVariantType t, void *v, void *dari) {
	FUNGSI(GetVariantFromTypeConstructor, "get_variant_from_type_constructor")(t)(v, dari);
}
static int64_t bulat(const void *v) { int64_t x = 0; dari_varian(GDEXTENSION_VARIANT_TYPE_INT, &x, v); return x; }
static double pecahan(const void *v) { double x = 0; dari_varian(GDEXTENSION_VARIANT_TYPE_FLOAT, &x, v); return x; }
static int64_t panjang(const void *v) {
	static Nama n("size");
	Varian r;
	GDExtensionCallError e;
	FUNGSI(VariantCall, "variant_call")((GDExtensionVariantPtr)v, n.d, nullptr, 0, &r, &e);
	int64_t x = e.error == GDEXTENSION_CALL_OK ? bulat(&r) : 0;
	FUNGSI(VariantDestroy, "variant_destroy")(&r);
	return x;
}
static void buang(GDExtensionVariantType t, void *x) { FUNGSI(VariantGetPtrDestructor, "variant_get_ptr_destructor")(t)(x); }

enum { MULAI, BINGKAI, SUARA, SELESAI };
static void panggil(void *mana, GDExtensionClassInstancePtr ini, const GDExtensionConstVariantPtr *a, GDExtensionInt n, GDExtensionVariantPtr r, GDExtensionCallError *e) {
	static const int perlu[] = { 4, 1, 3, 0 };
	static const GDExtensionVariantType T_INT = GDEXTENSION_VARIANT_TYPE_INT, T_FLOAT = GDEXTENSION_VARIANT_TYPE_FLOAT,
		T_BAIT = GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, T_V2 = GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY;
	static const GDExtensionVariantType jenis[4][4] = { { T_INT, T_INT, T_INT, T_INT }, { T_BAIT }, { T_V2, T_FLOAT, T_FLOAT }, {} };
	int k = (int)(intptr_t)mana;
	Perekam *p = (Perekam *)ini;
	if (n != perlu[k]) { e->error = n < perlu[k] ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS; e->expected = perlu[k]; return; }
	auto jenis_v = FUNGSI(VariantGetType, "variant_get_type");
	for (int i = 0; i < n; i++) {
		GDExtensionVariantType t = jenis_v(a[i]);
		if (t != jenis[k][i] && !(jenis[k][i] == T_FLOAT && t == T_INT)) { e->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT; e->argument = i; e->expected = jenis[k][i]; return; }
	}
	e->error = GDEXTENSION_CALL_OK;
	if (k == SELESAI) {
		Bait b = p->selesai();
		Larik kosong, isi;
		Varian v, ukuran, sisa;
		int64_t m = (int64_t)b.size();
		FUNGSI(VariantGetPtrConstructor, "variant_get_ptr_constructor")(T_BAIT, 0)(&kosong, nullptr);
		ke_varian(T_BAIT, &v, &kosong);
		buang(T_BAIT, &kosong);
		ke_varian(T_INT, &ukuran, &m);
		static Nama resize("resize");
		const GDExtensionConstVariantPtr arg[1] = { &ukuran };
		GDExtensionCallError e2;
		FUNGSI(VariantCall, "variant_call")(&v, resize.d, arg, 1, &sisa, &e2);
		FUNGSI(VariantDestroy, "variant_destroy")(&sisa);
		dari_varian(T_BAIT, &isi, &v);
		FUNGSI(VariantDestroy, "variant_destroy")(&v);
		if (m) memcpy(FUNGSI(PackedByteArrayOperatorIndex, "packed_byte_array_operator_index")(&isi, 0), b.data(), b.size());
		ke_varian(T_BAIT, r, &isi);
		buang(T_BAIT, &isi);
		return;
	}
	bool ok = false;
	if (k == MULAI) ok = p->mulai((int)bulat(a[0]), (int)bulat(a[1]), (int)bulat(a[2]), (int)bulat(a[3]));
	else {
		int64_t m = panjang(a[0]);
		Larik x;
		dari_varian(jenis[k][0], &x, a[0]);
		if (m > 0 && k == BINGKAI) ok = p->bingkai(FUNGSI(PackedByteArrayOperatorIndexConst, "packed_byte_array_operator_index_const")(&x, 0), m);
		if (m > 0 && k == SUARA) ok = p->suara((const float *)FUNGSI(PackedVector2ArrayOperatorIndexConst, "packed_vector2_array_operator_index_const")(&x, 0), m, pecahan(a[1]), pecahan(a[2]));
		buang(jenis[k][0], &x);
	}
	GDExtensionBool j = ok;
	ke_varian(GDEXTENSION_VARIANT_TYPE_BOOL, r, &j);
}

static GDExtensionObjectPtr buat(void *) {
	static Nama induk("RefCounted"), kelas("PerekamVideo");
	GDExtensionObjectPtr o = FUNGSI(ClassdbConstructObject, "classdb_construct_object")(induk.d);
	FUNGSI(ObjectSetInstance, "object_set_instance")(o, kelas.d, new Perekam());
	return o;
}
static void hapus(void *, GDExtensionClassInstancePtr p) { delete (Perekam *)p; }

static void nyala(void *, GDExtensionInitializationLevel l) {
	if (l != GDEXTENSION_INITIALIZATION_SCENE) return;
	static Nama kelas("PerekamVideo"), induk("RefCounted"), kosong("");
	static Tulisan t("");
	GDExtensionClassCreationInfo3 c = {};
	c.is_exposed = 1;
	c.create_instance_func = buat;
	c.free_instance_func = hapus;
	FUNGSI(ClassdbRegisterExtensionClass3, "classdb_register_extension_class3")(pustaka, kelas.d, induk.d, &c);
	static const struct { const char *nama; GDExtensionVariantType hasil; int n; GDExtensionVariantType a[4]; } M[] = {
		{ "mulai", GDEXTENSION_VARIANT_TYPE_BOOL, 4, { GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_INT } },
		{ "bingkai", GDEXTENSION_VARIANT_TYPE_BOOL, 1, { GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY } },
		{ "suara", GDEXTENSION_VARIANT_TYPE_BOOL, 3, { GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY, GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_FLOAT } },
		{ "selesai", GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, 0, {} } };
	static const char *nama_arg[] = { "a", "b", "c", "d" };
	for (int i = 0; i < 4; i++) {
		Nama n(M[i].nama);
		std::vector<Nama> na;
		for (int k = 0; k < M[i].n; k++) na.push_back(Nama(nama_arg[k]));
		GDExtensionPropertyInfo a[4], h = { M[i].hasil, kosong.d, kosong.d, 0, t.d, 6 };
		GDExtensionClassMethodArgumentMetadata meta[4] = {};
		for (int k = 0; k < M[i].n; k++) a[k] = { M[i].a[k], na[k].d, kosong.d, 0, t.d, 6 };
		GDExtensionClassMethodInfo m = {};
		m.name = n.d;
		m.method_userdata = (void *)(intptr_t)i;
		m.call_func = panggil;
		m.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
		m.has_return_value = 1;
		m.return_value_info = &h;
		m.argument_count = M[i].n;
		m.arguments_info = a;
		m.arguments_metadata = meta;
		FUNGSI(ClassdbRegisterExtensionClassMethod, "classdb_register_extension_class_method")(pustaka, kelas.d, &m);
	}
}
static void padam(void *, GDExtensionInitializationLevel l) {
	if (l != GDEXTENSION_INITIALIZATION_SCENE) return;
	Nama kelas("PerekamVideo");
	FUNGSI(ClassdbUnregisterExtensionClass, "classdb_unregister_extension_class")(pustaka, kelas.d);
}

extern "C"
#ifdef _WIN32
__declspec(dllexport)
#else
__attribute__((visibility("default")))
#endif
GDExtensionBool perekam_video_mulai(GDExtensionInterfaceGetProcAddress f, GDExtensionClassLibraryPtr l, GDExtensionInitialization *r) {
	ambil = f;
	pustaka = l;
	r->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	r->initialize = nyala;
	r->deinitialize = padam;
	return 1;
}
#endif
