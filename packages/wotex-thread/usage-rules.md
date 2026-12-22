# Wotex Thread usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-thread/specs/catalogue.yaml)
says which parts are implemented.

## Choosing a client

- Use `Wotex.Thread.Daemon` to look at a network. You start, configure and supervise
  `ot-daemon` yourself.
- Use `Wotex.Thread.OpenThread` to manage a network. Pass its program, radio, interface,
  storage and owner yourself.
- Do not use this package to control lights or read sensors. Thread only connects them.

## Datasets

- Treat an Operational Dataset as a password. Export its bytes only to someone who may
  join the network.
- Validate a dataset with `validate_dataset/4` before you use it.

## Changing a network

- Form a network, update a dataset and admit devices only when someone asked for it, each
  as its own step.
- Do not treat an accepted update as active, or an admitted device as connected. Check
  the state.
- Do not repeat a failed change automatically. After `effect: :unknown`, read the state
  first.
- Admit one device by its identity, for a short time.

## Following the state

- Supervise the receiving process. An error message ends the subscription.
- Close it with `unsubscribe/2`, and wait for the result.
