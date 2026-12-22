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
    <td style="white-space: nowrap; text-align: right">1761.67 K</td>
    <td style="white-space: nowrap; text-align: right">0.57 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;797.23%</td>
    <td style="white-space: nowrap; text-align: right">0.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.71 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">560.90 K</td>
    <td style="white-space: nowrap; text-align: right">1.78 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;461.36%</td>
    <td style="white-space: nowrap; text-align: right">1.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2.79 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.73 K</td>
    <td style="white-space: nowrap; text-align: right">579.57 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.19%</td>
    <td style="white-space: nowrap; text-align: right">570.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">713.93 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">1761.67 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">560.90 K</td>
    <td style="white-space: nowrap; text-align: right">3.14x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.73 K</td>
    <td style="white-space: nowrap; text-align: right">1021.01x</td>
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
    <td style="white-space: nowrap">505.14 KB</td>
    <td>316.95x</td>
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
    <td style="white-space: nowrap; text-align: right">1779.87 K</td>
    <td style="white-space: nowrap; text-align: right">0.56 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;831.37%</td>
    <td style="white-space: nowrap; text-align: right">0.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.71 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">2.95 K</td>
    <td style="white-space: nowrap; text-align: right">338.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.41%</td>
    <td style="white-space: nowrap; text-align: right">337.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">360.75 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.08 K</td>
    <td style="white-space: nowrap; text-align: right">922.62 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.47%</td>
    <td style="white-space: nowrap; text-align: right">911.71 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1111.05 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">1779.87 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">2.95 K</td>
    <td style="white-space: nowrap; text-align: right">603.15x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.08 K</td>
    <td style="white-space: nowrap; text-align: right">1642.15x</td>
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
    <td style="white-space: nowrap">504.91 KB</td>
    <td>333.14x</td>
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
    <td style="white-space: nowrap; text-align: right">2.41 K</td>
    <td style="white-space: nowrap; text-align: right">414.84 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.99%</td>
    <td style="white-space: nowrap; text-align: right">393.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">525.63 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">1.86 K</td>
    <td style="white-space: nowrap; text-align: right">536.40 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.40%</td>
    <td style="white-space: nowrap; text-align: right">514.17 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">653.05 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">0.42 K</td>
    <td style="white-space: nowrap; text-align: right">2399.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.93%</td>
    <td style="white-space: nowrap; text-align: right">2384.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2668.46 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">2.41 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">1.86 K</td>
    <td style="white-space: nowrap; text-align: right">1.29x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">0.42 K</td>
    <td style="white-space: nowrap; text-align: right">5.78x</td>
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