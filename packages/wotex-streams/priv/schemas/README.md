# Stream grammar version 1

Each object in `stream.json` lists all required fields. Extra fields are
invalid. A positive integer in a rule is an inclusive ceiling with minimum
one. An array lists the complete string vocabulary. A named object refers to
its closed fields. A trailing question mark also admits null.

The scalar rules, ordered collections, cross-field limits and port lifecycle
are defined in the stream values and lifecycle specification. Native frame
payloads are binary. The example vector represents its payload separately
as hexadecimal bytes solely for storage. The schema describes decoded maps.
A wire reader must reject duplicate members before constructing a map.
