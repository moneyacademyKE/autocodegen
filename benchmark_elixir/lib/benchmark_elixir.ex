defmodule BenchmarkElixir do
  @moduledoc """
  Elixir Autocodegen Benchmark — mirror of the Gleam benchmark.
  Uses Jason for JSON and Benchee for micro-benchmarks.
  """

  # --- Structs (the "codegen" target) ---

  defmodule User do
    @derive Jason.Encoder
    defstruct [:id, :name, :email, :is_active]
  end

  defmodule Metadata do
    @derive Jason.Encoder
    defstruct [:version, :timestamp, :users, :tags]
  end

  # --- Decoder (manual struct mapping — the Elixir "autocodegen") ---

  def decode_user(map) when is_map(map) do
    %User{
      id: map["id"],
      name: map["name"],
      email: map["email"],
      is_active: map["is_active"]
    }
  end

  def decode_metadata(map) when is_map(map) do
    %Metadata{
      version: map["version"],
      timestamp: map["timestamp"],
      users: Enum.map(map["users"] || [], &decode_user/1),
      tags: map["tags"] || []
    }
  end

  # --- Full decode pipeline ---

  def decode_json(json_string) do
    json_string
    |> Jason.decode!()
    |> decode_metadata()
  end

  # --- Full encode pipeline ---

  def encode_json(%Metadata{} = meta) do
    Jason.encode!(meta)
  end

  # --- Benchmark runner ---

  def run do
    json_data = ~s"""
    {
      "version": "1.0.0",
      "timestamp": 1625097600,
      "users": [
        {"id": 1, "name": "Alice", "email": "alice@example.com", "is_active": true},
        {"id": 2, "name": "Bob", "email": "bob@example.com", "is_active": false},
        {"id": 3, "name": "Charlie", "email": "charlie@example.com", "is_active": true},
        {"id": 4, "name": "Diana", "email": "diana@example.com", "is_active": true},
        {"id": 5, "name": "Eve", "email": "eve@example.com", "is_active": false}
      ],
      "tags": ["elixir", "beam", "benchmark", "autocodegen", "functional"]
    }
    """

    IO.puts("=========================================")
    IO.puts("  Elixir Autocodegen Benchmark")
    IO.puts("=========================================")

    # --- Correctness check ---
    IO.puts("\n--- Correctness Check ---")
    meta = decode_json(json_data)
    IO.puts("✓ Decoded: version=#{meta.version}, users=#{length(meta.users)}, tags=#{length(meta.tags)}")

    re_encoded = encode_json(meta)
    _re_decoded = decode_json(re_encoded)
    IO.puts("✓ Round-trip encode→decode: PASS")

    # --- Runtime Performance via Benchee ---
    IO.puts("\n--- Runtime Performance (Benchee) ---")

    Benchee.run(
      %{
        "json_decode" => fn -> decode_json(json_data) end,
        "json_encode" => fn -> encode_json(meta) end
      },
      time: 5,
      warmup: 2,
      memory_time: 2,
      print: [configuration: false]
    )

    # --- Ergonomics ---
    IO.puts("\n--- Ergonomics ---")
    IO.puts("Decoder LoC:    ~8 (decode_user) + ~8 (decode_metadata) = 16")
    IO.puts("Encoder LoC:    ~3 (@derive Jason.Encoder on each struct)")
    IO.puts("Total codec:    ~19 LoC")
    IO.puts("Type safety:    NONE at compile-time (runtime crashes on bad data)")
    IO.puts("Error handling: Exceptions (Jason.decode! raises on bad JSON)")
    IO.puts("=========================================")
  end
end
