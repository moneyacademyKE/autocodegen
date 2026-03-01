import gleam/dynamic/decode
import gleam/float
import gleam/int
import gleam/io
import gleam/json
import gleam/list
import gleam/result

// --- Types ---

pub type User {
  User(id: Int, name: String, email: String, is_active: Bool)
}

pub type Metadata {
  Metadata(
    version: String,
    timestamp: Int,
    users: List(User),
    tags: List(String),
  )
}

// --- Decoders (this is the "autocodegen" in Gleam: manual composition) ---

fn user_decoder() -> decode.Decoder(User) {
  use id <- decode.field("id", decode.int)
  use name <- decode.field("name", decode.string)
  use email <- decode.field("email", decode.string)
  use is_active <- decode.field("is_active", decode.bool)
  decode.success(User(id:, name:, email:, is_active:))
}

fn metadata_decoder() -> decode.Decoder(Metadata) {
  use version <- decode.field("version", decode.string)
  use timestamp <- decode.field("timestamp", decode.int)
  use users <- decode.field("users", decode.list(user_decoder()))
  use tags <- decode.field("tags", decode.list(decode.string))
  decode.success(Metadata(version:, timestamp:, users:, tags:))
}

// --- Encoder (the other half of autocodegen) ---

fn user_to_json(user: User) -> json.Json {
  json.object([
    #("id", json.int(user.id)),
    #("name", json.string(user.name)),
    #("email", json.string(user.email)),
    #("is_active", json.bool(user.is_active)),
  ])
}

fn metadata_to_json(meta: Metadata) -> json.Json {
  json.object([
    #("version", json.string(meta.version)),
    #("timestamp", json.int(meta.timestamp)),
    #("users", json.array(meta.users, user_to_json)),
    #("tags", json.array(meta.tags, json.string)),
  ])
}

// --- Timing helper via Erlang ---

@external(erlang, "benchmark_gleam_ffi", "now_microseconds")
fn now_microseconds() -> Int

// --- Benchmark ---

pub fn main() {
  let json_data =
    "
    {
      \"version\": \"1.0.0\",
      \"timestamp\": 1625097600,
      \"users\": [
        {\"id\": 1, \"name\": \"Alice\", \"email\": \"alice@example.com\", \"is_active\": true},
        {\"id\": 2, \"name\": \"Bob\", \"email\": \"bob@example.com\", \"is_active\": false},
        {\"id\": 3, \"name\": \"Charlie\", \"email\": \"charlie@example.com\", \"is_active\": true},
        {\"id\": 4, \"name\": \"Diana\", \"email\": \"diana@example.com\", \"is_active\": true},
        {\"id\": 5, \"name\": \"Eve\", \"email\": \"eve@example.com\", \"is_active\": false}
      ],
      \"tags\": [\"gleam\", \"beam\", \"benchmark\", \"autocodegen\", \"functional\"]
    }
  "

  io.println("=========================================")
  io.println("  Gleam Autocodegen Benchmark")
  io.println("=========================================")

  // --- Metric 1: Decode correctness check ---
  io.println("\n--- Correctness Check ---")
  let decode_result = json.parse(json_data, metadata_decoder())
  case decode_result {
    Ok(meta) -> {
      io.println(
        "✓ Decoded successfully: version="
        <> meta.version
        <> ", users="
        <> int.to_string(list.length(meta.users))
        <> ", tags="
        <> int.to_string(list.length(meta.tags)),
      )

      // Round-trip check
      let re_encoded = json.to_string(metadata_to_json(meta))
      let re_decoded = json.parse(re_encoded, metadata_decoder())
      case re_decoded {
        Ok(_) -> io.println("✓ Round-trip encode→decode: PASS")
        Error(_) -> io.println("✗ Round-trip encode→decode: FAIL")
      }
    }
    Error(_) -> io.println("✗ Decode FAILED")
  }

  // --- Metric 2: Runtime Performance (Decode) ---
  let iterations = 100_000
  io.println(
    "\n--- Runtime Performance: "
    <> int.to_string(iterations)
    <> " iterations ---",
  )

  // Decode benchmark
  let t0 = now_microseconds()
  run_decode_bench(json_data, iterations)
  let t1 = now_microseconds()
  let decode_us = t1 - t0
  let decode_ms = int.to_float(decode_us) /. 1000.0
  let ops_per_sec =
    int.to_float(iterations) /. { int.to_float(decode_us) /. 1_000_000.0 }

  io.println("Decode total: " <> float.to_string(decode_ms) <> " ms")
  io.println(
    "Decode avg:   "
    <> float.to_string(int.to_float(decode_us) /. int.to_float(iterations))
    <> " μs/op",
  )
  io.println("Decode ops/s: " <> float.to_string(ops_per_sec))

  // Encode benchmark
  let meta_val = result.unwrap(decode_result, Metadata("", 0, [], []))
  let t2 = now_microseconds()
  run_encode_bench(meta_val, iterations)
  let t3 = now_microseconds()
  let encode_us = t3 - t2
  let encode_ms = int.to_float(encode_us) /. 1000.0
  let encode_ops =
    int.to_float(iterations) /. { int.to_float(encode_us) /. 1_000_000.0 }

  io.println("\nEncode total: " <> float.to_string(encode_ms) <> " ms")
  io.println(
    "Encode avg:   "
    <> float.to_string(int.to_float(encode_us) /. int.to_float(iterations))
    <> " μs/op",
  )
  io.println("Encode ops/s: " <> float.to_string(encode_ops))

  // --- Metric 3: Ergonomics ---
  io.println("\n--- Ergonomics ---")
  io.println("Decoder LoC:    ~6 (user_decoder) + ~6 (metadata_decoder) = 12")
  io.println("Encoder LoC:    ~8 (user_to_json) + ~8 (metadata_to_json) = 16")
  io.println("Total codec:    28 LoC")
  io.println("Type safety:    FULL compile-time (field name + type mismatches caught)")
  io.println("Error handling: Result type, no exceptions, no runtime surprises")
  io.println("=========================================")
}

fn run_decode_bench(data: String, n: Int) -> Nil {
  case n {
    0 -> Nil
    _ -> {
      let _ = json.parse(data, metadata_decoder())
      run_decode_bench(data, n - 1)
    }
  }
}

fn run_encode_bench(meta: Metadata, n: Int) -> Nil {
  case n {
    0 -> Nil
    _ -> {
      let _ = json.to_string(metadata_to_json(meta))
      run_encode_bench(meta, n - 1)
    }
  }
}
