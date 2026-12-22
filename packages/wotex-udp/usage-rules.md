# Wotex UDP usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-udp/specs/catalogue.yaml)
says which parts are implemented.

## Sockets

- Use numeric addresses. Resolve names and choose the network interface yourself.
- Close the socket when you are done. A socket from `Wotex.UDP.open/1` also closes when
  the process that opened it ends, even normally.
- Use `Wotex.UDP.child_spec/2` for a socket that must live longer. Check permissions
  and interfaces before you let it restart, and get a new handle afterwards.
- Do not change or build a handle yourself.

## Sending and receiving

- Give every call a timeout.
- `:ok` means that the local system accepted the packet, not that it arrived.
- Do not trust the data or the sender's address. Check both in your protocol.
- On `:overload`, do less work. Do not try again in a loop.
- The system may drop packets. Do not report a number of lost packets that you cannot
  know.

## Broadcast and multicast

- Turn each on explicitly. Multicast also needs `multicast_interface`.
- Use IPv4 addresses for broadcast and IPv4 groups, not IPv4-mapped IPv6 addresses.
- A group address that ends in `.255` is still multicast. For a subnet's own broadcast
  address, check the subnet mask yourself.
- Join and leave a group with the same interface: a real IPv4 address or an IPv6
  interface number above 0. On Linux, a socket that listens on all addresses or on a
  group has at most 256 group and interface pairs.
- Leave groups when you shut down. Close the socket when the network changes.
- A failed multicast route closes the socket and cancels waiting calls. Check the route
  before you open a new one.
- After leaving, a read can return `:membership_mismatch` and drop the rest of its
  batch. Open a new socket before you join the same group again.
- Never reply automatically to an unverified sender. Limit your total replies across
  sockets and for each sender. An empty packet also counts towards the limit.
