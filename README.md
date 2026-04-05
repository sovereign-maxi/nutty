# Nutty

Client-side [Cashu](https://cashu.space) BDHKE operations (Alice's half),
compiled to WebAssembly.

Built with [`k256`](https://crates.io/crates/k256) (pure Rust, no C
dependencies) for the `wasm32-unknown-unknown` target. No `wasm-bindgen` — raw
`extern "C"` exports loaded directly via `WebAssembly.instantiateStreaming()`.

## What it does

| Capability | Spec |
|---|---|
| Hash-to-curve (try-and-increment) | [NUT-00](https://github.com/cashubtc/nuts/blob/main/00.md) |
| Step 1 Alice — blinding (`B' = Y + r*G`) | [NUT-00](https://github.com/cashubtc/nuts/blob/main/00.md) |
| Step 3 Alice — unblinding (`C = C' - r*K`) | [NUT-00](https://github.com/cashubtc/nuts/blob/main/00.md) |
| DLEQ proof verification | [NUT-12](https://github.com/cashubtc/nuts/blob/main/12.md) |

All functions operate on raw byte buffers via WASM linear memory. The host
(browser JS) is responsible for memory management (`alloc`/`dealloc`),
randomness (`crypto.getRandomValues()`), and hex encoding.

## Design decisions

- **No `wasm-bindgen`** — raw `extern "C"` keeps the build simple and avoids
  npm/Node.js dependencies entirely.
- **No `getrandom`** — the JS host generates all randomness via
  `crypto.getRandomValues()` and passes it in. This avoids the fragile
  `getrandom` → JS import bridge.
- **`#![no_std]`** — minimal binary size (~42 KB release). A simple bump
  allocator backs `alloc` via `memory.grow`.
- **`k256` instead of `secp256k1`** — pure Rust, no C compiler needed for
  WASM. Produces identical SEC1 compressed point outputs on the same curve.

## Prerequisites

- Rust toolchain (stable)
- `wasm32-unknown-unknown` target: `rustup target add wasm32-unknown-unknown`

## Build

```bash
make build
# => target/wasm32-unknown-unknown/release/nutty.wasm (~42 KB)
```

## Exports

| Function | Signature | Purpose |
|----------|-----------|---------|
| `alloc` | `(len: u32) -> *mut u8` | Allocate WASM memory for JS |
| `dealloc` | `(ptr: *mut u8, len: u32)` | Free WASM memory |
| `hash_to_curve` | `(msg_ptr, msg_len, out_33) -> i32` | NUT-00 hash-to-curve |
| `step1_alice` | `(secret_ptr, secret_len, r_32, out_bprime_33) -> i32` | Blind: `B' = H(x) + r*G` |
| `step3_alice` | `(cprime_33, r_32, mintpk_33, out_c_33) -> i32` | Unblind: `C = C' - r*K` |
| `verify_dleq` | `(pk_33, bp_33, cp_33, e_32, s_32) -> i32` | Verify DLEQ proof |

All crypto functions return `0` on success, negative on error.

## Usage from JS

```js
const response = fetch("/assets/nutty.wasm")
const { instance } = await WebAssembly.instantiateStreaming(response, {})
const wasm = instance.exports

// Allocate, copy bytes in, call, copy bytes out, free
const secretPtr = wasm.alloc(32)
new Uint8Array(wasm.memory.buffer, secretPtr, 32).set(secret)

const rPtr = wasm.alloc(32)
new Uint8Array(wasm.memory.buffer, rPtr, 32).set(r)

const outPtr = wasm.alloc(33)
const rc = wasm.step1_alice(secretPtr, 32, rPtr, outPtr)
if (rc !== 0) throw new Error(`step1_alice failed: ${rc}`)

const bPrime = new Uint8Array(wasm.memory.buffer, outPtr, 33).slice()

wasm.dealloc(secretPtr, 32)
wasm.dealloc(rPtr, 32)
wasm.dealloc(outPtr, 33)
```

See [`cashew_wasm.js`](https://github.com/example/minted/blob/main/assets/js/cashew_wasm.js)
for a complete JS wrapper with `step1Alice()`, `step3Alice()`, and
`verifyDleqProof()` convenience functions.

## Development

### Pre-commit Hook

```bash
# Enable pre-commit hooks (fmt, clippy, tests, wasm build)
git config core.hooksPath hooks
```

## Companion: Cashew

[Cashew](gitea@pwq45mhk2fzyldzycvmi6alcxj7ku3ht2oo4qkngya52dwcpvm57d7ad.onion:Rylatech/cashew.git)
implements Bob's half (mint-side) as an Elixir NIF using `secp256k1`. Together
they form a complete BDHKE implementation split across client and server:

| Role | Crate | Runtime |
|------|-------|---------|
| Alice (client) | **nutty** (`k256`) | Browser WASM |
| Bob (mint) | **cashew** (`secp256k1`) | BEAM NIF |

Both use standard SEC1 compressed point encoding on secp256k1 — outputs are
interchangeable.

## License

MIT
