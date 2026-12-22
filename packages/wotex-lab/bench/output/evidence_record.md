# Evidence record admission, canonical digests and fixture trees

`Wotex.Lab.Evidence.Record` and `Wotex.Lab.Evidence.Digest` over run
records with 8, 128 and 1,024 fixture digests, input references and
assertions (1,024 is the record's collection bound), 24 dependencies
(the eight WoTEx packages with `archive: :missing`, 16 Hex packages with
an archive digest), the default runner budgets and this host's
toolchain strings. The fixtures are files of about 2 KiB in seven lane
directories of a temporary tree.

`new: validate and scan` is `Wotex.Lab.Evidence.Record.new/1`: every
field's shape and bound, the `sha256:` form of every digest, and the
scan of every value for callbacks, process identities, filesystem paths
and credential material. `from_map: read back` is
`Wotex.Lab.Evidence.Record.from_map/1` on the record's string-keyed map,
which reads keys back only as existing atoms and validates again.
`digest: canonical encoding and SHA-256` is
`Wotex.Lab.Evidence.Record.digest/1`:
`Wotex.Lab.Evidence.Record.to_map/1`, the canonical encoding with
`Wotex.JSON.encode/1` and the SHA-256 of the bytes. `digest the fixture
tree` is `Wotex.Lab.Evidence.Digest.tree/2`: reading and digesting every
fixture file and hashing the sorted `path\0digest` lines. Every job
compares its result with the value computed before the run.


## System

Benchmark suite executing on the following system:

<table style="width: 1%">
  <tr>
    <th style="width: 1%; white-space: nowrap">Operating System</th>
    <td>macOS</td>
  </tr><tr>
    <th style="white-space: nowrap">CPU Information</th>
    <td style="white-space: nowrap">Apple M5 Pro</td>
  </tr><tr>
    <th style="white-space: nowrap">Number of Available Cores</th>
    <td style="white-space: nowrap">18</td>
  </tr><tr>
    <th style="white-space: nowrap">Available Memory</th>
    <td style="white-space: nowrap">48 GB</td>
  </tr><tr>
    <th style="white-space: nowrap">Elixir Version</th>
    <td style="white-space: nowrap">1.20.2</td>
  </tr><tr>
    <th style="white-space: nowrap">Erlang Version</th>
    <td style="white-space: nowrap">29.0.4</td>
  </tr>
</table>

## Configuration

Benchmark suite executing with the following configuration:

<table style="width: 1%">
  <tr>
    <th style="width: 1%">:time</th>
    <td style="white-space: nowrap">3 s</td>
  </tr><tr>
    <th>:parallel</th>
    <td style="white-space: nowrap">1</td>
  </tr><tr>
    <th>:warmup</th>
    <td style="white-space: nowrap">1 s</td>
  </tr>
</table>

## Statistics



__Input: 1024 fixtures__

Run Time

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Deviation</th>
    <th style="text-align: right">Median</th>
    <th style="text-align: right">99th&nbsp;%</th>
  </tr>

  <tr>
    <td style="white-space: nowrap">digest: canonical encoding and SHA-256</td>
    <td style="white-space: nowrap; text-align: right">707.87</td>
    <td style="white-space: nowrap; text-align: right">1.41 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.83%</td>
    <td style="white-space: nowrap; text-align: right">1.37 ms</td>
    <td style="white-space: nowrap; text-align: right">1.98 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new: validate and scan</td>
    <td style="white-space: nowrap; text-align: right">234.59</td>
    <td style="white-space: nowrap; text-align: right">4.26 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.87%</td>
    <td style="white-space: nowrap; text-align: right">4.21 ms</td>
    <td style="white-space: nowrap; text-align: right">4.83 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">from_map: read back</td>
    <td style="white-space: nowrap; text-align: right">220.71</td>
    <td style="white-space: nowrap; text-align: right">4.53 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.47%</td>
    <td style="white-space: nowrap; text-align: right">4.42 ms</td>
    <td style="white-space: nowrap; text-align: right">5.85 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">digest the fixture tree</td>
    <td style="white-space: nowrap; text-align: right">17.39</td>
    <td style="white-space: nowrap; text-align: right">57.51 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.59%</td>
    <td style="white-space: nowrap; text-align: right">55.39 ms</td>
    <td style="white-space: nowrap; text-align: right">69.16 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">digest: canonical encoding and SHA-256</td>
    <td style="white-space: nowrap;text-align: right">707.87</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new: validate and scan</td>
    <td style="white-space: nowrap; text-align: right">234.59</td>
    <td style="white-space: nowrap; text-align: right">3.02x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">from_map: read back</td>
    <td style="white-space: nowrap; text-align: right">220.71</td>
    <td style="white-space: nowrap; text-align: right">3.21x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">digest the fixture tree</td>
    <td style="white-space: nowrap; text-align: right">17.39</td>
    <td style="white-space: nowrap; text-align: right">40.71x</td>
  </tr>

</table>



Memory Usage

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">digest: canonical encoding and SHA-256</td>
    <td style="white-space: nowrap">3.06 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">new: validate and scan</td>
    <td style="white-space: nowrap">1.78 MB</td>
    <td>0.58x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">from_map: read back</td>
    <td style="white-space: nowrap">1.87 MB</td>
    <td>0.61x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">digest the fixture tree</td>
    <td style="white-space: nowrap">9.71 MB</td>
    <td>3.17x</td>
  </tr>
</table>



__Input: 128 fixtures__

Run Time

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Deviation</th>
    <th style="text-align: right">Median</th>
    <th style="text-align: right">99th&nbsp;%</th>
  </tr>

  <tr>
    <td style="white-space: nowrap">digest: canonical encoding and SHA-256</td>
    <td style="white-space: nowrap; text-align: right">5.23 K</td>
    <td style="white-space: nowrap; text-align: right">191.14 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;14.74%</td>
    <td style="white-space: nowrap; text-align: right">187.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">361.09 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new: validate and scan</td>
    <td style="white-space: nowrap; text-align: right">1.60 K</td>
    <td style="white-space: nowrap; text-align: right">624.43 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.47%</td>
    <td style="white-space: nowrap; text-align: right">617.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">810.18 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">from_map: read back</td>
    <td style="white-space: nowrap; text-align: right">1.50 K</td>
    <td style="white-space: nowrap; text-align: right">666.69 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.50%</td>
    <td style="white-space: nowrap; text-align: right">651.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">872.55 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">digest the fixture tree</td>
    <td style="white-space: nowrap; text-align: right">0.164 K</td>
    <td style="white-space: nowrap; text-align: right">6103.55 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.80%</td>
    <td style="white-space: nowrap; text-align: right">5856.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">9005.66 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">digest: canonical encoding and SHA-256</td>
    <td style="white-space: nowrap;text-align: right">5.23 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new: validate and scan</td>
    <td style="white-space: nowrap; text-align: right">1.60 K</td>
    <td style="white-space: nowrap; text-align: right">3.27x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">from_map: read back</td>
    <td style="white-space: nowrap; text-align: right">1.50 K</td>
    <td style="white-space: nowrap; text-align: right">3.49x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">digest the fixture tree</td>
    <td style="white-space: nowrap; text-align: right">0.164 K</td>
    <td style="white-space: nowrap; text-align: right">31.93x</td>
  </tr>

</table>



Memory Usage

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">digest: canonical encoding and SHA-256</td>
    <td style="white-space: nowrap">470.69 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">new: validate and scan</td>
    <td style="white-space: nowrap">274.03 KB</td>
    <td>0.58x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">from_map: read back</td>
    <td style="white-space: nowrap">288.24 KB</td>
    <td>0.61x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">digest the fixture tree</td>
    <td style="white-space: nowrap">1267.42 KB</td>
    <td>2.69x</td>
  </tr>
</table>



__Input: 8 fixtures__

Run Time

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Deviation</th>
    <th style="text-align: right">Median</th>
    <th style="text-align: right">99th&nbsp;%</th>
  </tr>

  <tr>
    <td style="white-space: nowrap">digest: canonical encoding and SHA-256</td>
    <td style="white-space: nowrap; text-align: right">27.61 K</td>
    <td style="white-space: nowrap; text-align: right">36.22 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.45%</td>
    <td style="white-space: nowrap; text-align: right">35.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">46.54 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new: validate and scan</td>
    <td style="white-space: nowrap; text-align: right">7.57 K</td>
    <td style="white-space: nowrap; text-align: right">132.15 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;16.20%</td>
    <td style="white-space: nowrap; text-align: right">126.04 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">183.64 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">from_map: read back</td>
    <td style="white-space: nowrap; text-align: right">6.90 K</td>
    <td style="white-space: nowrap; text-align: right">144.84 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;14.90%</td>
    <td style="white-space: nowrap; text-align: right">141.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">232.36 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">digest the fixture tree</td>
    <td style="white-space: nowrap; text-align: right">1.78 K</td>
    <td style="white-space: nowrap; text-align: right">563.15 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;26.30%</td>
    <td style="white-space: nowrap; text-align: right">514.94 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1224.17 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">digest: canonical encoding and SHA-256</td>
    <td style="white-space: nowrap;text-align: right">27.61 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new: validate and scan</td>
    <td style="white-space: nowrap; text-align: right">7.57 K</td>
    <td style="white-space: nowrap; text-align: right">3.65x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">from_map: read back</td>
    <td style="white-space: nowrap; text-align: right">6.90 K</td>
    <td style="white-space: nowrap; text-align: right">4.0x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">digest the fixture tree</td>
    <td style="white-space: nowrap; text-align: right">1.78 K</td>
    <td style="white-space: nowrap; text-align: right">15.55x</td>
  </tr>

</table>



Memory Usage

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">digest: canonical encoding and SHA-256</td>
    <td style="white-space: nowrap">112.38 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">new: validate and scan</td>
    <td style="white-space: nowrap">65.95 KB</td>
    <td>0.59x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">from_map: read back</td>
    <td style="white-space: nowrap">70.71 KB</td>
    <td>0.63x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">digest the fixture tree</td>
    <td style="white-space: nowrap">124.79 KB</td>
    <td>1.11x</td>
  </tr>
</table>