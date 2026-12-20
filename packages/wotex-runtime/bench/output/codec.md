# Exact JSON decoding and trusted task execution

The pure decoder and registered BEAM executor receive the same bytes.
Inputs cover a small decimal, the same decimal padded to the input
limit and a list at the node limit. The registered path uses a
prebuilt plan with a synthetic deployment pin and an existing local
supervisor. Each call creates a fresh deadline, checks current
admission, starts a temporary task and validates the correlated
result. The encoder receives the already decoded value. Allocation
samples do not establish peak, worker or native
memory bounds. No protocol exchange occurs.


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



__Input: decimal, 6 bytes__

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
    <td style="white-space: nowrap">encode typed value</td>
    <td style="white-space: nowrap; text-align: right">1622.90 K</td>
    <td style="white-space: nowrap; text-align: right">0.62 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;747.00%</td>
    <td style="white-space: nowrap; text-align: right">0.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.83 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">536.71 K</td>
    <td style="white-space: nowrap; text-align: right">1.86 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;380.20%</td>
    <td style="white-space: nowrap; text-align: right">1.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2.71 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.75 K</td>
    <td style="white-space: nowrap; text-align: right">570.11 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.63%</td>
    <td style="white-space: nowrap; text-align: right">568.04 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">635.25 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode typed value</td>
    <td style="white-space: nowrap;text-align: right">1622.90 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">536.71 K</td>
    <td style="white-space: nowrap; text-align: right">3.02x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.75 K</td>
    <td style="white-space: nowrap; text-align: right">925.23x</td>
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
    <td style="white-space: nowrap">encode typed value</td>
    <td style="white-space: nowrap">1.59 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap">4.28 KB</td>
    <td>2.69x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap">507.41 KB</td>
    <td>318.38x</td>
  </tr>
</table>



__Input: decimal, 65,536 bytes__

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
    <td style="white-space: nowrap">encode typed value</td>
    <td style="white-space: nowrap; text-align: right">1630.00 K</td>
    <td style="white-space: nowrap; text-align: right">0.61 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;731.10%</td>
    <td style="white-space: nowrap; text-align: right">0.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.79 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">3.18 K</td>
    <td style="white-space: nowrap; text-align: right">314.06 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.32%</td>
    <td style="white-space: nowrap; text-align: right">308.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">347.17 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.14 K</td>
    <td style="white-space: nowrap; text-align: right">879.64 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.16%</td>
    <td style="white-space: nowrap; text-align: right">875.85 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">961.86 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode typed value</td>
    <td style="white-space: nowrap;text-align: right">1630.00 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">3.18 K</td>
    <td style="white-space: nowrap; text-align: right">511.92x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.14 K</td>
    <td style="white-space: nowrap; text-align: right">1433.82x</td>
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
    <td style="white-space: nowrap">encode typed value</td>
    <td style="white-space: nowrap">1.52 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap">4.03 KB</td>
    <td>2.66x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap">507.43 KB</td>
    <td>334.8x</td>
  </tr>
</table>



__Input: list, 1,024 nodes__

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
    <td style="white-space: nowrap">encode typed value</td>
    <td style="white-space: nowrap; text-align: right">2.23 K</td>
    <td style="white-space: nowrap; text-align: right">448.03 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.38%</td>
    <td style="white-space: nowrap; text-align: right">438.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">593.46 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">1.73 K</td>
    <td style="white-space: nowrap; text-align: right">579.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.38%</td>
    <td style="white-space: nowrap; text-align: right">572.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">759.67 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">0.43 K</td>
    <td style="white-space: nowrap; text-align: right">2337.68 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.60%</td>
    <td style="white-space: nowrap; text-align: right">2333.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2560.63 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode typed value</td>
    <td style="white-space: nowrap;text-align: right">2.23 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">1.73 K</td>
    <td style="white-space: nowrap; text-align: right">1.29x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">0.43 K</td>
    <td style="white-space: nowrap; text-align: right">5.22x</td>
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
    <td style="white-space: nowrap">encode typed value</td>
    <td style="white-space: nowrap">1.25 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap">1.65 MB</td>
    <td>1.32x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap">2.99 MB</td>
    <td>2.39x</td>
  </tr>
</table>