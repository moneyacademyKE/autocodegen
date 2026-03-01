-module(benchmark_gleam_ffi).
-export([now_microseconds/0]).

now_microseconds() ->
    erlang:monotonic_time(microsecond).
