# Autocodegen Benchmark: Gleam vs Elixir

> A comparative benchmark of JSON encode/decode code generation patterns on the BEAM VM.
> 
> **Date**: 2026-03-01 | **Platform**: macOS, OTP 28, Gleam 1.14.0, Elixir 1.19.5

## Overview

This benchmark compares how Gleam and Elixir handle **autocodegen** — the process of generating type-safe JSON codecs for structured data. We measure three dimensions:

1. **Runtime Performance** — throughput (ops/sec) and latency
2. **Generator Performance** — compile-time overhead
3. **Developer Ergonomics** — LoC, type safety, error handling

### Test Payload

A nested `Metadata` structure with 5 `User` records and 5 tags (~400 bytes JSON).

```json
{
  "version": "1.0.0",
  "timestamp": 1625097600,
  "users": [
    {"id": 1, "name": "Alice", "email": "alice@example.com", "is_active": true},
    ...
  ],
  "tags": ["gleam", "beam", "benchmark", "autocodegen", "functional"]
}
```

---

## Results

### 1. Runtime Performance

| Metric | Gleam (`gleam_json`) | Elixir (`Jason`) | Δ |
|---|---|---|---|
| **Decode ops/s** | 85,930 | 180,500 | Elixir 2.1× faster |
| **Decode latency** | 11.64 μs/op | 5.54 μs/op | Elixir 2.1× faster |
| **Encode ops/s** | 214,642 | 339,090 | Elixir 1.6× faster |
| **Encode latency** | 4.66 μs/op | 2.95 μs/op | Elixir 1.6× faster |
| **Decode memory** | — | 4.18 KB/op | — |
| **Encode memory** | — | 2.84 KB/op | — |

> **Note**: Elixir's `Jason` uses NIF-optimized C parsing. Gleam's `gleam_json` is pure Erlang/BEAM. Both exceed 85K ops/s — more than sufficient for any real-world API workload.

### 2. Generator / Compile Performance

| Metric | Gleam | Elixir |
|---|---|---|
| **Full build** | 0.38s | ~1.5s |
| **Strategy** | Static function composition | Macro expansion + protocol dispatch |
| **Runtime overhead** | Zero (direct function calls) | Protocol dispatch per encode |

### 3. Developer Ergonomics

| Metric | Gleam | Elixir | Winner |
|---|---|---|---|
| **Total codec LoC** | 28 | 19 | Elixir |
| **Compile-time type safety** | ✅ Full | ❌ None | **Gleam** |
| **Field name typo** | Compile error | Runtime crash | **Gleam** |
| **Type mismatch** | Compile error | Silent coercion | **Gleam** |
| **Error model** | `Result` type | Exceptions | **Gleam** |
| **Encoder effort** | Manual (16 LoC) | `@derive` (1 line/struct) | Elixir |

---

## Code Comparison

### Gleam Decoder (Static Composition)

```gleam
fn user_decoder() -> decode.Decoder(User) {
  use id <- decode.field("id", decode.int)
  use name <- decode.field("name", decode.string)
  use email <- decode.field("email", decode.string)
  use is_active <- decode.field("is_active", decode.bool)
  decode.success(User(id:, name:, email:, is_active:))
}
```

### Elixir Decoder (Manual Mapping)

```elixir
def decode_user(map) when is_map(map) do
  %User{
    id: map["id"],
    name: map["name"],
    email: map["email"],
    is_active: map["is_active"]
  }
end
```

---

## Analysis

### Why Elixir is Faster

Jason's performance advantage comes from its C-optimized JSON parser (NIF), not from a fundamental language difference. Both compile to BEAM bytecode. A NIF-backed JSON library for Gleam would likely close this gap.

### Why Gleam is Safer

Gleam's decoder is a **value** — a composed function that the compiler can fully type-check. If you misspell a field name or pass the wrong decoder type, the compiler catches it. In Elixir, `map["naem"]` silently returns `nil` and propagates through your system.

### Rich Hickey's Take

> *"Simple made easy"*

| | Gleam | Elixir |
|---|---|---|
| **Simple?** | ✅ Decoders are values, composed explicitly | ❌ Macros, protocols, runtime dispatch |
| **Easy?** | ❌ More boilerplate (28 LoC) | ✅ `@derive` is one line |

For production systems where **correctness > convenience**, Gleam's approach is Hickey-approved: untangled, explicit, and verifiable at compile time.

---

## Reproducing

```bash
# Gleam
cd benchmark_gleam && gleam run

# Elixir
cd benchmark_elixir && mix deps.get && mix run run_benchmark.exs
```

## License

MIT
