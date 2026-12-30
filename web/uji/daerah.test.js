// Paket peta kecamatan untuk Jelajah: daftar dan berkasnya harus cocok, kalau tidak game menolak unduhannya.
import test from 'node:test'
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { readFileSync, readdirSync } from 'node:fs'
import { inflateSync } from 'node:zlib'

const di = new URL('../daerah/', import.meta.url)

test('daftar paket cocok dengan berkas petanya', () => {
  const b = readFileSync(new URL('paket.bin', di))
  const isi = inflateSync(b.subarray(4))
  assert.equal(isi.length, b.readUInt32LE(0))
  const { versi, paket } = JSON.parse(isi)
  assert.equal(versi, 1)
  const ada = []
  for (const [kab, isinya] of Object.entries(paket)) {
    for (const [kode, [panjang, sidik, rumah]] of Object.entries(isinya)) {
      assert.ok(kode.startsWith(kab + '.'), kode)
      const f = readFileSync(new URL(kode + '.f27', di))
      assert.equal(f.length, panjang, kode)
      assert.ok(panjang < 4 * 1024 * 1024, kode + ' melewati batas unduhan game')
      assert.equal(createHash('sha256').update(f).digest('hex').slice(0, 16), sidik, kode)
      assert.ok(rumah > 0, kode)
      ada.push(kode + '.f27')
    }
  }
  assert.deepEqual(readdirSync(di).filter((n) => n.endsWith('.f27')).sort(), ada.sort())
})

test('sumber peta disebut di samping berkasnya', () => {
  assert.match(readFileSync(new URL('LISENSI.txt', di), 'utf8'), /OpenStreetMap[\s\S]*ODbL/)
})
