# Wotex UDP usage rules

These rules describe the completed normative usage contract. The package
catalogue records implementation status separately.

- Construct numeric local and remote endpoints explicitly. The consumer owns
  name resolution and interface selection.
- Create a finite configuration before explicitly opening a socket. Close the
  socket on shutdown. A socket opened with `Wotex.UDP.open/1` closes when
  its opener exits, even normally. Use `Wotex.UDP.child_spec/2` for a socket
  that must outlive the opening process. The default
  child is temporary. Check permissions before choosing a replacement.
- Pass the opaque handle unchanged. Obtain a fresh handle from each replacement
  owner. Numeric limits and scope indices must be integers.
- Supply finite deadlines. A successful send proves only local OS acceptance.
- Use native IPv4 addresses for broadcast and IPv4 multicast. A group
  ending in `.255` still requires multicast permission. Check directed
  broadcasts against the subnet mask before selecting unicast.
- Admit broadcast and multicast explicitly. Enabling multicast requires an
  explicit `multicast_interface` for egress. Join each receive group on a
  concrete interface; wildcard addresses, index zero and conflicting IPv6
  scopes are refused. Release memberships during shutdown. Close on interface
  changes. A multicast route failure retires the entire owner and cancels
  pending work. Open a new socket only after revalidating the route.
- On Linux wildcard and group binds, budget at most 256 active group and
  interface pairs. Join and leave with the same unambiguous IPv4 address
  or IPv6 interface index. A read after leave can report
  `:membership_mismatch` for a queued datagram and discard a partial batch.
  Reopen for a fresh queue before reusing a membership.
- Treat incoming bytes and source metadata as untrusted. Interpret payloads
  in the consumer protocol layer, under its own correlation and policy.
- Set `max_group_sends_per_second` and `max_group_bytes_per_second` for
  broadcast and multicast together. An empty send costs one attempt. On
  `:overload`, shed work. Never reply automatically to an unverified source.
  Enforce aggregate and per-peer budgets across sockets in the consumer.
- Budget datagram bytes, queued bytes, receive credits and concurrent work.
  The OS may drop datagrams under load; do not fabricate a loss count.
