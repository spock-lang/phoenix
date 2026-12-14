defmodule Phoenix.Transports.WebSocketNilSubprotocolsDstTest do
  use ExUnit.Case, async: true
  import Plug.Test
  import Plug.Conn

  defmodule Endpoint do
    def config(:code_reloader), do: false
    def config(:check_origin), do: false
    def config(_), do: nil
  end

  defmodule DummySocket do
    @behaviour Phoenix.Socket.Transport
    def child_spec(_), do: :ignore
    def connect(_), do: :error
    def init(s), do: {:ok, s}
    def handle_in(_, s), do: {:ok, s}
    def handle_info(_, s), do: {:ok, s}
    def terminate(_, _), do: :ok
  end

  setup do
    if :ets.whereis(Endpoint) == :undefined do
      :ets.new(Endpoint, [:named_table, :public, :set])
    end
    :ok
  end

  test "returns 403 instead of crashing with improper list when auth_token: true and subprotocols: nil" do
    opts = Phoenix.Socket.Transport.load_config([auth_token: true, subprotocols: nil, check_origin: false], Phoenix.Transports.WebSocket)
    conn =
      conn(:get, "/socket/websocket")
      |> put_req_header("sec-websocket-protocol", "unsupported-proto")
      |> Phoenix.Transports.WebSocket.call({Endpoint, DummySocket, opts})

    assert conn.status == 403
    assert conn.halted
  end
end
