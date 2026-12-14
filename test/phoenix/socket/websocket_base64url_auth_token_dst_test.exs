defmodule Phoenix.Transports.WebSocketBase64UrlAuthTokenDstTest do
  use ExUnit.Case, async: true
  import Plug.Test
  import Plug.Conn

  defmodule Endpoint do
    def config(:code_reloader), do: false
    def config(:check_origin), do: false
    def config(_), do: nil
  end

  defmodule CaptureSocket do
    @behaviour Phoenix.Socket.Transport
    def child_spec(_), do: :ignore
    def connect(%{connect_info: info}) do
      send(self(), {:auth_token, info[:auth_token]})
      :error
    end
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

  test "accepts RFC 4648 base64url auth tokens containing - and _ in base64url.bearer.phx." do
    raw_token = <<0xFB, 0xEF, 0xBE, 0xFF, 0x3E, 0x3F>>
    b64url = Base.url_encode64(raw_token, padding: false)
    assert String.contains?(b64url, "-") and String.contains?(b64url, "_")

    opts = Phoenix.Socket.Transport.load_config([auth_token: true, check_origin: false], Phoenix.Transports.WebSocket)
    conn =
      conn(:get, "/socket/websocket")
      |> put_req_header("sec-websocket-protocol", "phoenix, base64url.bearer.phx." <> b64url)
      |> Phoenix.Transports.WebSocket.call({Endpoint, CaptureSocket, opts})

    assert conn.status == 403
    assert_received {:auth_token, ^raw_token}
  end
end
