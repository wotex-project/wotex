# Local WebRTC attachment

Cycles include validation, supervision, open, start, a 1,024-byte handoff attempt and retirement. The clock and both peer observations are fixed. Memory covers the measuring process. No signaling or network time.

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
    <td style="white-space: nowrap">validate attachment</td>
    <td style="white-space: nowrap; text-align: right">11.94 K</td>
    <td style="white-space: nowrap; text-align: right">83.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.06%</td>
    <td style="white-space: nowrap; text-align: right">83.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">102.29 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">retire on peer loss</td>
    <td style="white-space: nowrap; text-align: right">1.84 K</td>
    <td style="white-space: nowrap; text-align: right">544.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.08%</td>
    <td style="white-space: nowrap; text-align: right">540.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">650.39 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">one message and close</td>
    <td style="white-space: nowrap; text-align: right">1.71 K</td>
    <td style="white-space: nowrap; text-align: right">585.02 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.40%</td>
    <td style="white-space: nowrap; text-align: right">579.15 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">699.35 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">validate attachment</td>
    <td style="white-space: nowrap;text-align: right">11.94 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">retire on peer loss</td>
    <td style="white-space: nowrap; text-align: right">1.84 K</td>
    <td style="white-space: nowrap; text-align: right">6.5x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">one message and close</td>
    <td style="white-space: nowrap; text-align: right">1.71 K</td>
    <td style="white-space: nowrap; text-align: right">6.99x</td>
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
    <td style="white-space: nowrap">validate attachment</td>
    <td style="white-space: nowrap">102.44 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">retire on peer loss</td>
    <td style="white-space: nowrap">144.77 KB</td>
    <td>1.41x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">one message and close</td>
    <td style="white-space: nowrap">154.33 KB</td>
    <td>1.51x</td>
  </tr>
</table>