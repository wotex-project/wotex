# Wotex Zigbee ZCL codecs

Finite revision 8 attribute reports, writes, reporting configuration, failure responses and Poll Control Check-in near the 128 byte frame bound. Values are synthetic.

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
    <td style="white-space: nowrap">decode Check-in</td>
    <td style="white-space: nowrap; text-align: right">24.10 M</td>
    <td style="white-space: nowrap; text-align: right">41.50 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4390.39%</td>
    <td style="white-space: nowrap; text-align: right">42 ns</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode one-attribute report</td>
    <td style="white-space: nowrap; text-align: right">6.35 M</td>
    <td style="white-space: nowrap; text-align: right">157.54 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3108.47%</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
    <td style="white-space: nowrap; text-align: right">250 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode 64-byte string report</td>
    <td style="white-space: nowrap; text-align: right">5.00 M</td>
    <td style="white-space: nowrap; text-align: right">200.02 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1923.99%</td>
    <td style="white-space: nowrap; text-align: right">166 ns</td>
    <td style="white-space: nowrap; text-align: right">333 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode mixed scalar report</td>
    <td style="white-space: nowrap; text-align: right">3.44 M</td>
    <td style="white-space: nowrap; text-align: right">290.35 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2249.55%</td>
    <td style="white-space: nowrap; text-align: right">250 ns</td>
    <td style="white-space: nowrap; text-align: right">459 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode 31 write failures</td>
    <td style="white-space: nowrap; text-align: right">3.28 M</td>
    <td style="white-space: nowrap; text-align: right">304.41 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2019.20%</td>
    <td style="white-space: nowrap; text-align: right">250 ns</td>
    <td style="white-space: nowrap; text-align: right">583 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode 31-attribute report</td>
    <td style="white-space: nowrap; text-align: right">0.80 M</td>
    <td style="white-space: nowrap; text-align: right">1256.29 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;393.08%</td>
    <td style="white-space: nowrap; text-align: right">1167 ns</td>
    <td style="white-space: nowrap; text-align: right">2208 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode 12 reporting records</td>
    <td style="white-space: nowrap; text-align: right">0.30 M</td>
    <td style="white-space: nowrap; text-align: right">3382.89 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;200.09%</td>
    <td style="white-space: nowrap; text-align: right">3208 ns</td>
    <td style="white-space: nowrap; text-align: right">4958 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode 31 writes</td>
    <td style="white-space: nowrap; text-align: right">0.20 M</td>
    <td style="white-space: nowrap; text-align: right">4933.12 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;72.30%</td>
    <td style="white-space: nowrap; text-align: right">4792 ns</td>
    <td style="white-space: nowrap; text-align: right">9041 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">revalidate 31 writes</td>
    <td style="white-space: nowrap; text-align: right">0.187 M</td>
    <td style="white-space: nowrap; text-align: right">5341.38 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;75.49%</td>
    <td style="white-space: nowrap; text-align: right">5208 ns</td>
    <td style="white-space: nowrap; text-align: right">9042 ns</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">decode Check-in</td>
    <td style="white-space: nowrap;text-align: right">24.10 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode one-attribute report</td>
    <td style="white-space: nowrap; text-align: right">6.35 M</td>
    <td style="white-space: nowrap; text-align: right">3.8x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode 64-byte string report</td>
    <td style="white-space: nowrap; text-align: right">5.00 M</td>
    <td style="white-space: nowrap; text-align: right">4.82x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode mixed scalar report</td>
    <td style="white-space: nowrap; text-align: right">3.44 M</td>
    <td style="white-space: nowrap; text-align: right">7.0x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode 31 write failures</td>
    <td style="white-space: nowrap; text-align: right">3.28 M</td>
    <td style="white-space: nowrap; text-align: right">7.34x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode 31-attribute report</td>
    <td style="white-space: nowrap; text-align: right">0.80 M</td>
    <td style="white-space: nowrap; text-align: right">30.27x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode 12 reporting records</td>
    <td style="white-space: nowrap; text-align: right">0.30 M</td>
    <td style="white-space: nowrap; text-align: right">81.52x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode 31 writes</td>
    <td style="white-space: nowrap; text-align: right">0.20 M</td>
    <td style="white-space: nowrap; text-align: right">118.87x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">revalidate 31 writes</td>
    <td style="white-space: nowrap; text-align: right">0.187 M</td>
    <td style="white-space: nowrap; text-align: right">128.71x</td>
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
    <td style="white-space: nowrap">decode Check-in</td>
    <td style="white-space: nowrap">0.156 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode one-attribute report</td>
    <td style="white-space: nowrap">0.70 KB</td>
    <td>4.5x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode 64-byte string report</td>
    <td style="white-space: nowrap">0.89 KB</td>
    <td>5.7x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode mixed scalar report</td>
    <td style="white-space: nowrap">1.62 KB</td>
    <td>10.35x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode 31 write failures</td>
    <td style="white-space: nowrap">3.52 KB</td>
    <td>22.55x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode 31-attribute report</td>
    <td style="white-space: nowrap">11.67 KB</td>
    <td>74.7x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode 12 reporting records</td>
    <td style="white-space: nowrap">8.16 KB</td>
    <td>52.25x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode 31 writes</td>
    <td style="white-space: nowrap">25.92 KB</td>
    <td>165.9x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">revalidate 31 writes</td>
    <td style="white-space: nowrap">21.26 KB</td>
    <td>136.05x</td>
  </tr>
</table>