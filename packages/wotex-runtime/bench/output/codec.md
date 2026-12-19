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
    <td style="white-space: nowrap; text-align: right">1805.49 K</td>
    <td style="white-space: nowrap; text-align: right">0.55 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;819.73%</td>
    <td style="white-space: nowrap; text-align: right">0.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.67 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">597.80 K</td>
    <td style="white-space: nowrap; text-align: right">1.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;411.92%</td>
    <td style="white-space: nowrap; text-align: right">1.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2.50 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.74 K</td>
    <td style="white-space: nowrap; text-align: right">574.66 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.94%</td>
    <td style="white-space: nowrap; text-align: right">570.04 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">666.85 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">1805.49 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">597.80 K</td>
    <td style="white-space: nowrap; text-align: right">3.02x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.74 K</td>
    <td style="white-space: nowrap; text-align: right">1037.54x</td>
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
    <td style="white-space: nowrap">506.43 KB</td>
    <td>317.76x</td>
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
    <td style="white-space: nowrap; text-align: right">1842.39 K</td>
    <td style="white-space: nowrap; text-align: right">0.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;880.58%</td>
    <td style="white-space: nowrap; text-align: right">0.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.67 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">3.11 K</td>
    <td style="white-space: nowrap; text-align: right">321.40 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.36%</td>
    <td style="white-space: nowrap; text-align: right">319.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">353.07 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.12 K</td>
    <td style="white-space: nowrap; text-align: right">894.56 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.57%</td>
    <td style="white-space: nowrap; text-align: right">893.71 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">996.50 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">1842.39 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">3.11 K</td>
    <td style="white-space: nowrap; text-align: right">592.15x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.12 K</td>
    <td style="white-space: nowrap; text-align: right">1648.12x</td>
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
    <td style="white-space: nowrap">506.45 KB</td>
    <td>334.15x</td>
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
    <td style="white-space: nowrap; text-align: right">2.49 K</td>
    <td style="white-space: nowrap; text-align: right">401.80 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.40%</td>
    <td style="white-space: nowrap; text-align: right">380.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">518.59 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">1.92 K</td>
    <td style="white-space: nowrap; text-align: right">520.41 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.98%</td>
    <td style="white-space: nowrap; text-align: right">494.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">662.63 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">0.43 K</td>
    <td style="white-space: nowrap; text-align: right">2346.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.47%</td>
    <td style="white-space: nowrap; text-align: right">2336.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2523.68 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">2.49 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">1.92 K</td>
    <td style="white-space: nowrap; text-align: right">1.3x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">0.43 K</td>
    <td style="white-space: nowrap; text-align: right">5.84x</td>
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