# Single-channel profile processing

An offline profile with one installed binding. Inputs are loaded before timing. Each interpretation revalidates the compiled projection and one signed integer report.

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
    <td style="white-space: nowrap">parse profile</td>
    <td style="white-space: nowrap; text-align: right">20.06 K</td>
    <td style="white-space: nowrap; text-align: right">49.85 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.85%</td>
    <td style="white-space: nowrap; text-align: right">50.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">60.71 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse stale capture</td>
    <td style="white-space: nowrap; text-align: right">3.12 K</td>
    <td style="white-space: nowrap; text-align: right">320.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5.28%</td>
    <td style="white-space: nowrap; text-align: right">318.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">372.86 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">compile with capture</td>
    <td style="white-space: nowrap; text-align: right">3.02 K</td>
    <td style="white-space: nowrap; text-align: right">330.94 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.11%</td>
    <td style="white-space: nowrap; text-align: right">329.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">384.14 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret missing sentinel</td>
    <td style="white-space: nowrap; text-align: right">2.04 K</td>
    <td style="white-space: nowrap; text-align: right">491.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.52%</td>
    <td style="white-space: nowrap; text-align: right">490.73 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">542.87 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret sample</td>
    <td style="white-space: nowrap; text-align: right">1.99 K</td>
    <td style="white-space: nowrap; text-align: right">502.52 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.43%</td>
    <td style="white-space: nowrap; text-align: right">501.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">569.22 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">parse profile</td>
    <td style="white-space: nowrap;text-align: right">20.06 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse stale capture</td>
    <td style="white-space: nowrap; text-align: right">3.12 K</td>
    <td style="white-space: nowrap; text-align: right">6.43x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">compile with capture</td>
    <td style="white-space: nowrap; text-align: right">3.02 K</td>
    <td style="white-space: nowrap; text-align: right">6.64x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret missing sentinel</td>
    <td style="white-space: nowrap; text-align: right">2.04 K</td>
    <td style="white-space: nowrap; text-align: right">9.86x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret sample</td>
    <td style="white-space: nowrap; text-align: right">1.99 K</td>
    <td style="white-space: nowrap; text-align: right">10.08x</td>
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
    <td style="white-space: nowrap">parse profile</td>
    <td style="white-space: nowrap">75.73 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">refuse stale capture</td>
    <td style="white-space: nowrap">668.58 KB</td>
    <td>8.83x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">compile with capture</td>
    <td style="white-space: nowrap">605.66 KB</td>
    <td>8.0x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">interpret missing sentinel</td>
    <td style="white-space: nowrap">813.99 KB</td>
    <td>10.75x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">interpret sample</td>
    <td style="white-space: nowrap">828.77 KB</td>
    <td>10.94x</td>
  </tr>
</table>