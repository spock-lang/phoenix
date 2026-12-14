defmodule Phoenix.Transports.LongPollInvalidBase64DstTest do
  use ExUnit.Case, async: true
  import Plug.Test
  import Plug.Conn

  defmodule Endpoint do
    def config(:code_reloader), do: false
    def config(:check_origin), do: false
    def config(:secret_key_base), do: String.duplicate("s", 64)
    def config(:pubsub_server), do: __MODULE__.PubSub
    def config(:endpoint_id), do: "ep_lp_b64"
    def config(_), do: nil
  end

  defmodule AcceptSocket do
    @behaviour Phoenix.Socket.Transport
    def child_spec(_), do: :ignore
    def connect(s), do: {:ok, s}
    def init(s), do: {:ok, s}
    def handle_in(_, s), do: {:ok, s}
    def handle_info(_, s), do: {:ok, s}
    def terminate(_, _), do: :ok
  end

  setup do
    if :ets.whereis(Endpoint) == :undefined do
      :ets.new(Endpoint, [:named_table, :public, :set])
    end
    start_supervised!({Phoenix.PubSub, name: Endpoint.PubSub})
    :ok
  end

  test "malformed base64 line in application/x-ndjson raises Plug.BadRequestError (400), not ArgumentError (500)" do
    opts = Phoenix.Socket.Transport.load_config([check_origin: false, window_ms: 200], Phoenix.Transports.LongPoll)
    priv_topic = "phx:lp:b64_dst_#{System.unique_integer([:positive])}"
    {:ok, server_pid} = DynamicSupervisor.start_child(Phoenix.Transports.LongPoll.Supervisor, {Phoenix.Transports.LongPoll.Server, {Endpoint, AcceptSocket, opts, %{}, priv_topic, %{}}})
    on_exit(fn -> if Process.alive?(server_pid), do: GenServer.stop(server_pid) end)
    token = Phoenix.Token.sign(Endpoint, Atom.to_string(Endpoint.PubSub), {:v1, "ep_lp_b64", server_pid, priv_topic}, opts[:crypto])

    conn =
      conn(:post, "/socket/longpoll", "!!!invalid_base64!!!")
      |> put_req_header("content-type", "application/x-ndjson")
      |> put_req_header("x-phoenix-longpoll-token", token)

    assert_raise Plug.BadRequestError, fn ->
      Phoenix.Transports.LongPoll.call(conn, {Endpoint, AcceptSocket, opts})
    end
  end
end
