"""mitmweb that refuses to connect to non-public addresses."""

import ipaddress
from asyncio.selector_events import BaseSelectorEventLoop

from mitmproxy.tools.main import mitmweb

_sock_connect = BaseSelectorEventLoop.sock_connect


# Patched here, not filtered by hostname in an addon: this receives the already
# resolved IP (no DNS rebinding), and if it breaks the proxy does not start.
async def _public_only_sock_connect(loop, sock, address):
    if not ipaddress.ip_address(address[0]).is_global:
        raise PermissionError(f"unagent blocked non-public address {address[0]}")
    await _sock_connect(loop, sock, address)


BaseSelectorEventLoop.sock_connect = _public_only_sock_connect
mitmweb()
