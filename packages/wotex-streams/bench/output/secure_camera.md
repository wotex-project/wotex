# Protected camera validation

CPU checks with prebuilt synthetic bytes. Admission includes descriptor and DER checks. No sockets, handshakes, credential retrieval or video decoding.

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
    <td style="white-space: nowrap">4</td>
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
    <td style="white-space: nowrap">check four H.264 payloads</td>
    <td style="white-space: nowrap; text-align: right">6.49 M</td>
    <td style="white-space: nowrap; text-align: right">0.154 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6880.57%</td>
    <td style="white-space: nowrap; text-align: right">0.0830 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.167 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse a short aggregate</td>
    <td style="white-space: nowrap; text-align: right">2.77 M</td>
    <td style="white-space: nowrap; text-align: right">0.36 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1849.81%</td>
    <td style="white-space: nowrap; text-align: right">0.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.58 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">check a 32-unit aggregate</td>
    <td style="white-space: nowrap; text-align: right">1.98 M</td>
    <td style="white-space: nowrap; text-align: right">0.51 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2382.40%</td>
    <td style="white-space: nowrap; text-align: right">0.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.67 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse a changed control</td>
    <td style="white-space: nowrap; text-align: right">0.116 M</td>
    <td style="white-space: nowrap; text-align: right">8.62 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;185.32%</td>
    <td style="white-space: nowrap; text-align: right">6.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">38.21 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate four replies</td>
    <td style="white-space: nowrap; text-align: right">0.0454 M</td>
    <td style="white-space: nowrap; text-align: right">22.02 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;57.44%</td>
    <td style="white-space: nowrap; text-align: right">19.17 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">61.44 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit a pinned route</td>
    <td style="white-space: nowrap; text-align: right">0.0247 M</td>
    <td style="white-space: nowrap; text-align: right">40.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;153.88%</td>
    <td style="white-space: nowrap; text-align: right">35.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">134.76 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">check four H.264 payloads</td>
    <td style="white-space: nowrap;text-align: right">6.49 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse a short aggregate</td>
    <td style="white-space: nowrap; text-align: right">2.77 M</td>
    <td style="white-space: nowrap; text-align: right">2.34x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">check a 32-unit aggregate</td>
    <td style="white-space: nowrap; text-align: right">1.98 M</td>
    <td style="white-space: nowrap; text-align: right">3.28x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse a changed control</td>
    <td style="white-space: nowrap; text-align: right">0.116 M</td>
    <td style="white-space: nowrap; text-align: right">55.95x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate four replies</td>
    <td style="white-space: nowrap; text-align: right">0.0454 M</td>
    <td style="white-space: nowrap; text-align: right">142.92x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit a pinned route</td>
    <td style="white-space: nowrap; text-align: right">0.0247 M</td>
    <td style="white-space: nowrap; text-align: right">262.88x</td>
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
    <td style="white-space: nowrap">check four H.264 payloads</td>
    <td style="white-space: nowrap">0.28 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">refuse a short aggregate</td>
    <td style="white-space: nowrap">3.19 KB</td>
    <td>11.33x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">check a 32-unit aggregate</td>
    <td style="white-space: nowrap">3.29 KB</td>
    <td>11.69x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">refuse a changed control</td>
    <td style="white-space: nowrap">5.31 KB</td>
    <td>18.89x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate four replies</td>
    <td style="white-space: nowrap">13.59 KB</td>
    <td>48.31x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">admit a pinned route</td>
    <td style="white-space: nowrap">58.29 KB</td>
    <td>207.25x</td>
  </tr>
</table>



Reduction Count

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">check four H.264 payloads</td>
    <td style="white-space: nowrap">18</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">refuse a short aggregate</td>
    <td style="white-space: nowrap">36</td>
    <td>2.0x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">check a 32-unit aggregate</td>
    <td style="white-space: nowrap">37</td>
    <td>2.06x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">refuse a changed control</td>
    <td style="white-space: nowrap">318</td>
    <td>17.67x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate four replies</td>
    <td style="white-space: nowrap">793</td>
    <td>44.06x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">admit a pinned route</td>
    <td style="white-space: nowrap">8389</td>
    <td>466.06x</td>
  </tr>
</table>