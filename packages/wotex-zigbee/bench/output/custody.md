# Wotex Zigbee consumer custody

Route, downlink and freshness tables with 8, 128 and 1,024 entries. Every call revalidates the complete supplied value. A full peer holds at most 128 downlinks and each stream retains one report.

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



__Input:    8 entries__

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
    <td style="white-space: nowrap">resolve a source</td>
    <td style="white-space: nowrap; text-align: right">647.99 K</td>
    <td style="white-space: nowrap; text-align: right">1.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;726.11%</td>
    <td style="white-space: nowrap; text-align: right">1.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1.92 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">expire downlinks</td>
    <td style="white-space: nowrap; text-align: right">310.33 K</td>
    <td style="white-space: nowrap; text-align: right">3.22 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;182.18%</td>
    <td style="white-space: nowrap; text-align: right">3.17 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">4.04 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">take one downlink</td>
    <td style="white-space: nowrap; text-align: right">206.05 K</td>
    <td style="white-space: nowrap; text-align: right">4.85 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;69.01%</td>
    <td style="white-space: nowrap; text-align: right">4.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">5.58 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">take one full peer</td>
    <td style="white-space: nowrap; text-align: right">159.40 K</td>
    <td style="white-space: nowrap; text-align: right">6.27 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;64.22%</td>
    <td style="white-space: nowrap; text-align: right">6.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">8.50 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">snapshot cadence</td>
    <td style="white-space: nowrap; text-align: right">110.17 K</td>
    <td style="white-space: nowrap; text-align: right">9.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;33.75%</td>
    <td style="white-space: nowrap; text-align: right">8.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">11.33 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">observe a report</td>
    <td style="white-space: nowrap; text-align: right">89.94 K</td>
    <td style="white-space: nowrap; text-align: right">11.12 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;27.74%</td>
    <td style="white-space: nowrap; text-align: right">11 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">14.17 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">resolve a source</td>
    <td style="white-space: nowrap;text-align: right">647.99 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">expire downlinks</td>
    <td style="white-space: nowrap; text-align: right">310.33 K</td>
    <td style="white-space: nowrap; text-align: right">2.09x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">take one downlink</td>
    <td style="white-space: nowrap; text-align: right">206.05 K</td>
    <td style="white-space: nowrap; text-align: right">3.14x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">take one full peer</td>
    <td style="white-space: nowrap; text-align: right">159.40 K</td>
    <td style="white-space: nowrap; text-align: right">4.07x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">snapshot cadence</td>
    <td style="white-space: nowrap; text-align: right">110.17 K</td>
    <td style="white-space: nowrap; text-align: right">5.88x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">observe a report</td>
    <td style="white-space: nowrap; text-align: right">89.94 K</td>
    <td style="white-space: nowrap; text-align: right">7.2x</td>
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
    <td style="white-space: nowrap">resolve a source</td>
    <td style="white-space: nowrap">2.21 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">expire downlinks</td>
    <td style="white-space: nowrap">3.25 KB</td>
    <td>1.47x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">take one downlink</td>
    <td style="white-space: nowrap">6.25 KB</td>
    <td>2.83x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">take one full peer</td>
    <td style="white-space: nowrap">7.76 KB</td>
    <td>3.51x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">snapshot cadence</td>
    <td style="white-space: nowrap">12.76 KB</td>
    <td>5.77x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">observe a report</td>
    <td style="white-space: nowrap">13.05 KB</td>
    <td>5.9x</td>
  </tr>
</table>



__Input:  128 entries__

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
    <td style="white-space: nowrap">resolve a source</td>
    <td style="white-space: nowrap; text-align: right">39.47 K</td>
    <td style="white-space: nowrap; text-align: right">25.34 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;18.78%</td>
    <td style="white-space: nowrap; text-align: right">24.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">33.58 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">expire downlinks</td>
    <td style="white-space: nowrap; text-align: right">18.13 K</td>
    <td style="white-space: nowrap; text-align: right">55.16 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.82%</td>
    <td style="white-space: nowrap; text-align: right">53.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">75.42 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">take one downlink</td>
    <td style="white-space: nowrap; text-align: right">12.39 K</td>
    <td style="white-space: nowrap; text-align: right">80.70 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.65%</td>
    <td style="white-space: nowrap; text-align: right">79.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">104.30 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">take one full peer</td>
    <td style="white-space: nowrap; text-align: right">9.56 K</td>
    <td style="white-space: nowrap; text-align: right">104.60 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;14.34%</td>
    <td style="white-space: nowrap; text-align: right">102.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">143.86 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">snapshot cadence</td>
    <td style="white-space: nowrap; text-align: right">6.54 K</td>
    <td style="white-space: nowrap; text-align: right">152.84 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.74%</td>
    <td style="white-space: nowrap; text-align: right">150.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">219.25 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">observe a report</td>
    <td style="white-space: nowrap; text-align: right">5.93 K</td>
    <td style="white-space: nowrap; text-align: right">168.68 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.96%</td>
    <td style="white-space: nowrap; text-align: right">164.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">246.94 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">resolve a source</td>
    <td style="white-space: nowrap;text-align: right">39.47 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">expire downlinks</td>
    <td style="white-space: nowrap; text-align: right">18.13 K</td>
    <td style="white-space: nowrap; text-align: right">2.18x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">take one downlink</td>
    <td style="white-space: nowrap; text-align: right">12.39 K</td>
    <td style="white-space: nowrap; text-align: right">3.19x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">take one full peer</td>
    <td style="white-space: nowrap; text-align: right">9.56 K</td>
    <td style="white-space: nowrap; text-align: right">4.13x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">snapshot cadence</td>
    <td style="white-space: nowrap; text-align: right">6.54 K</td>
    <td style="white-space: nowrap; text-align: right">6.03x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">observe a report</td>
    <td style="white-space: nowrap; text-align: right">5.93 K</td>
    <td style="white-space: nowrap; text-align: right">6.66x</td>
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
    <td style="white-space: nowrap">resolve a source</td>
    <td style="white-space: nowrap">48.40 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">expire downlinks</td>
    <td style="white-space: nowrap">62.48 KB</td>
    <td>1.29x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">take one downlink</td>
    <td style="white-space: nowrap">113.48 KB</td>
    <td>2.34x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">take one full peer</td>
    <td style="white-space: nowrap">140.30 KB</td>
    <td>2.9x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">snapshot cadence</td>
    <td style="white-space: nowrap">203.01 KB</td>
    <td>4.19x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">observe a report</td>
    <td style="white-space: nowrap">197.05 KB</td>
    <td>4.07x</td>
  </tr>
</table>



__Input: 1024 entries__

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
    <td style="white-space: nowrap">resolve a source</td>
    <td style="white-space: nowrap; text-align: right">4.78 K</td>
    <td style="white-space: nowrap; text-align: right">209.07 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.88%</td>
    <td style="white-space: nowrap; text-align: right">207.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">251.42 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">expire downlinks</td>
    <td style="white-space: nowrap; text-align: right">2.72 K</td>
    <td style="white-space: nowrap; text-align: right">368.07 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5.79%</td>
    <td style="white-space: nowrap; text-align: right">365.69 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">423.43 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">take one downlink</td>
    <td style="white-space: nowrap; text-align: right">1.66 K</td>
    <td style="white-space: nowrap; text-align: right">602.78 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.01%</td>
    <td style="white-space: nowrap; text-align: right">588.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">882.91 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">take one full peer</td>
    <td style="white-space: nowrap; text-align: right">1.60 K</td>
    <td style="white-space: nowrap; text-align: right">624.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.95%</td>
    <td style="white-space: nowrap; text-align: right">612.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">800.35 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">snapshot cadence</td>
    <td style="white-space: nowrap; text-align: right">0.79 K</td>
    <td style="white-space: nowrap; text-align: right">1258.30 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.70%</td>
    <td style="white-space: nowrap; text-align: right">1250.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1536.96 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">observe a report</td>
    <td style="white-space: nowrap; text-align: right">0.75 K</td>
    <td style="white-space: nowrap; text-align: right">1341.97 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5.91%</td>
    <td style="white-space: nowrap; text-align: right">1323.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1665.70 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">resolve a source</td>
    <td style="white-space: nowrap;text-align: right">4.78 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">expire downlinks</td>
    <td style="white-space: nowrap; text-align: right">2.72 K</td>
    <td style="white-space: nowrap; text-align: right">1.76x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">take one downlink</td>
    <td style="white-space: nowrap; text-align: right">1.66 K</td>
    <td style="white-space: nowrap; text-align: right">2.88x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">take one full peer</td>
    <td style="white-space: nowrap; text-align: right">1.60 K</td>
    <td style="white-space: nowrap; text-align: right">2.99x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">snapshot cadence</td>
    <td style="white-space: nowrap; text-align: right">0.79 K</td>
    <td style="white-space: nowrap; text-align: right">6.02x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">observe a report</td>
    <td style="white-space: nowrap; text-align: right">0.75 K</td>
    <td style="white-space: nowrap; text-align: right">6.42x</td>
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
    <td style="white-space: nowrap">resolve a source</td>
    <td style="white-space: nowrap">0.43 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">expire downlinks</td>
    <td style="white-space: nowrap">0.57 MB</td>
    <td>1.31x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">take one downlink</td>
    <td style="white-space: nowrap">1.01 MB</td>
    <td>2.34x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">take one full peer</td>
    <td style="white-space: nowrap">1.04 MB</td>
    <td>2.4x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">snapshot cadence</td>
    <td style="white-space: nowrap">1.63 MB</td>
    <td>3.77x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">observe a report</td>
    <td style="white-space: nowrap">1.57 MB</td>
    <td>3.63x</td>
  </tr>
</table>