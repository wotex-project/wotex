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
    <td style="white-space: nowrap; text-align: right">20.77 M</td>
    <td style="white-space: nowrap; text-align: right">0.0482 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3883.19%</td>
    <td style="white-space: nowrap; text-align: right">0.0420 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.0840 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode one-attribute report</td>
    <td style="white-space: nowrap; text-align: right">6.12 M</td>
    <td style="white-space: nowrap; text-align: right">0.163 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4044.76%</td>
    <td style="white-space: nowrap; text-align: right">0.125 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.25 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode 64-byte string report</td>
    <td style="white-space: nowrap; text-align: right">4.66 M</td>
    <td style="white-space: nowrap; text-align: right">0.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2841.70%</td>
    <td style="white-space: nowrap; text-align: right">0.125 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.29 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode 31 write failures</td>
    <td style="white-space: nowrap; text-align: right">3.25 M</td>
    <td style="white-space: nowrap; text-align: right">0.31 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2343.51%</td>
    <td style="white-space: nowrap; text-align: right">0.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.58 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode 31-attribute report</td>
    <td style="white-space: nowrap; text-align: right">0.78 M</td>
    <td style="white-space: nowrap; text-align: right">1.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;606.56%</td>
    <td style="white-space: nowrap; text-align: right">1.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2.63 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode 12 reporting records</td>
    <td style="white-space: nowrap; text-align: right">0.34 M</td>
    <td style="white-space: nowrap; text-align: right">2.97 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;219.67%</td>
    <td style="white-space: nowrap; text-align: right">2.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">4.79 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode 31 writes</td>
    <td style="white-space: nowrap; text-align: right">0.23 M</td>
    <td style="white-space: nowrap; text-align: right">4.32 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;117.95%</td>
    <td style="white-space: nowrap; text-align: right">4.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">7.58 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">revalidate 31 writes</td>
    <td style="white-space: nowrap; text-align: right">0.21 M</td>
    <td style="white-space: nowrap; text-align: right">4.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;135.55%</td>
    <td style="white-space: nowrap; text-align: right">4.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">9.29 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">20.77 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode one-attribute report</td>
    <td style="white-space: nowrap; text-align: right">6.12 M</td>
    <td style="white-space: nowrap; text-align: right">3.39x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode 64-byte string report</td>
    <td style="white-space: nowrap; text-align: right">4.66 M</td>
    <td style="white-space: nowrap; text-align: right">4.45x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode 31 write failures</td>
    <td style="white-space: nowrap; text-align: right">3.25 M</td>
    <td style="white-space: nowrap; text-align: right">6.39x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode 31-attribute report</td>
    <td style="white-space: nowrap; text-align: right">0.78 M</td>
    <td style="white-space: nowrap; text-align: right">26.72x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode 12 reporting records</td>
    <td style="white-space: nowrap; text-align: right">0.34 M</td>
    <td style="white-space: nowrap; text-align: right">61.77x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode 31 writes</td>
    <td style="white-space: nowrap; text-align: right">0.23 M</td>
    <td style="white-space: nowrap; text-align: right">89.61x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">revalidate 31 writes</td>
    <td style="white-space: nowrap; text-align: right">0.21 M</td>
    <td style="white-space: nowrap; text-align: right">100.25x</td>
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
    <td>4.45x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode 64-byte string report</td>
    <td style="white-space: nowrap">0.89 KB</td>
    <td>5.7x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode 31 write failures</td>
    <td style="white-space: nowrap">3.52 KB</td>
    <td>22.55x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode 31-attribute report</td>
    <td style="white-space: nowrap">11.43 KB</td>
    <td>73.15x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode 12 reporting records</td>
    <td style="white-space: nowrap">8.46 KB</td>
    <td>54.15x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode 31 writes</td>
    <td style="white-space: nowrap">26.55 KB</td>
    <td>169.95x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">revalidate 31 writes</td>
    <td style="white-space: nowrap">23.38 KB</td>
    <td>149.65x</td>
  </tr>
</table>