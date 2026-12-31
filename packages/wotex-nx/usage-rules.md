# Wotex Nx usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-nx/specs/catalogue.yaml)
says which parts are implemented.

## Input

- Give every observation its Thing, affordance, time, value, unit and quality.
- Give different reports at the same time distinct IDs. Within one series the
  lowest ID wins. If the time and ID both match, the first report wins.
- Use only number, integer, boolean and fixed-size array DataSchemas that the package
  accepts.
- List the features in the order that the model expects. The order is never guessed.
- Choose for each feature what happens when a reading is missing. Nothing is filled in or
  converted silently.
- To convert units, pass your own converter. Its result is checked again.

## Tensors

- Read the mask: 1 means measured, 0 means filled in.
- Keep all rows of a window together. They are one sample.

## Output

- Describe the output with an `OutputSchema` before you decode it.
- Treat every result as data. A suggested Action is not permission to invoke it.

## Outside this package

- Read clocks, choose and train models, run servings, store data and invoke Actions in
  your own application.
