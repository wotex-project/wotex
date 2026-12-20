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
    <td style="white-space: nowrap; text-align: right">1759.78 K</td>
    <td style="white-space: nowrap; text-align: right">0.57 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;858.76%</td>
    <td style="white-space: nowrap; text-align: right">0.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.67 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">561.35 K</td>
    <td style="white-space: nowrap; text-align: right">1.78 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;406.40%</td>
    <td style="white-space: nowrap; text-align: right">1.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">3.04 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.61 K</td>
    <td style="white-space: nowrap; text-align: right">621.72 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;14.49%</td>
    <td style="white-space: nowrap; text-align: right">594.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1044.01 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">1759.78 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">561.35 K</td>
    <td style="white-space: nowrap; text-align: right">3.13x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.61 K</td>
    <td style="white-space: nowrap; text-align: right">1094.08x</td>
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
    <td style="white-space: nowrap">505.13 KB</td>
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
    <td style="white-space: nowrap; text-align: right">1744.59 K</td>
    <td style="white-space: nowrap; text-align: right">0.57 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;854.94%</td>
    <td style="white-space: nowrap; text-align: right">0.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.71 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">2.99 K</td>
    <td style="white-space: nowrap; text-align: right">333.89 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.81%</td>
    <td style="white-space: nowrap; text-align: right">332.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">360.46 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.09 K</td>
    <td style="white-space: nowrap; text-align: right">919.85 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.34%</td>
    <td style="white-space: nowrap; text-align: right">918.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">990.01 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">1744.59 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">2.99 K</td>
    <td style="white-space: nowrap; text-align: right">582.5x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.09 K</td>
    <td style="white-space: nowrap; text-align: right">1604.75x</td>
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
    <td style="white-space: nowrap">504.89 KB</td>
    <td>333.13x</td>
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
    <td style="white-space: nowrap; text-align: right">2.43 K</td>
    <td style="white-space: nowrap; text-align: right">412.26 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;19.03%</td>
    <td style="white-space: nowrap; text-align: right">389.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">523.52 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">1.67 K</td>
    <td style="white-space: nowrap; text-align: right">599.73 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;42.36%</td>
    <td style="white-space: nowrap; text-align: right">556.15 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1007.63 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">0.43 K</td>
    <td style="white-space: nowrap; text-align: right">2343.14 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1.98%</td>
    <td style="white-space: nowrap; text-align: right">2333.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2492.12 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">2.43 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">pure JSON</td>
    <td style="white-space: nowrap; text-align: right">1.67 K</td>
    <td style="white-space: nowrap; text-align: right">1.45x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">0.43 K</td>
    <td style="white-space: nowrap; text-align: right">5.68x</td>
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