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
    <td style="white-space: nowrap">2</td>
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
    <td style="white-space: nowrap; text-align: right">18.30 K</td>
    <td style="white-space: nowrap; text-align: right">54.64 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;17.91%</td>
    <td style="white-space: nowrap; text-align: right">56.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">78.29 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">compile with capture</td>
    <td style="white-space: nowrap; text-align: right">2.58 K</td>
    <td style="white-space: nowrap; text-align: right">387.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;20.82%</td>
    <td style="white-space: nowrap; text-align: right">393.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">727.49 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret sample</td>
    <td style="white-space: nowrap; text-align: right">2.30 K</td>
    <td style="white-space: nowrap; text-align: right">435.62 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.79%</td>
    <td style="white-space: nowrap; text-align: right">432.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">516.08 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse stale capture</td>
    <td style="white-space: nowrap; text-align: right">2.03 K</td>
    <td style="white-space: nowrap; text-align: right">492.02 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;68.12%</td>
    <td style="white-space: nowrap; text-align: right">418.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2089.20 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret missing sentinel</td>
    <td style="white-space: nowrap; text-align: right">1.81 K</td>
    <td style="white-space: nowrap; text-align: right">553.15 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.38%</td>
    <td style="white-space: nowrap; text-align: right">571.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">680.35 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">18.30 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">compile with capture</td>
    <td style="white-space: nowrap; text-align: right">2.58 K</td>
    <td style="white-space: nowrap; text-align: right">7.09x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret sample</td>
    <td style="white-space: nowrap; text-align: right">2.30 K</td>
    <td style="white-space: nowrap; text-align: right">7.97x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse stale capture</td>
    <td style="white-space: nowrap; text-align: right">2.03 K</td>
    <td style="white-space: nowrap; text-align: right">9.0x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret missing sentinel</td>
    <td style="white-space: nowrap; text-align: right">1.81 K</td>
    <td style="white-space: nowrap; text-align: right">10.12x</td>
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
    <td style="white-space: nowrap">72.73 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">compile with capture</td>
    <td style="white-space: nowrap">571.05 KB</td>
    <td>7.85x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">interpret sample</td>
    <td style="white-space: nowrap">783.16 KB</td>
    <td>10.77x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">refuse stale capture</td>
    <td style="white-space: nowrap">709.32 KB</td>
    <td>9.75x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">interpret missing sentinel</td>
    <td style="white-space: nowrap">769.25 KB</td>
    <td>10.58x</td>
  </tr>
</table>