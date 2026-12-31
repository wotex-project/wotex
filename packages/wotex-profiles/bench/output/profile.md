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
    <td style="white-space: nowrap; text-align: right">17.70 K</td>
    <td style="white-space: nowrap; text-align: right">56.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;19.79%</td>
    <td style="white-space: nowrap; text-align: right">54.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">107.58 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">compile with capture</td>
    <td style="white-space: nowrap; text-align: right">2.96 K</td>
    <td style="white-space: nowrap; text-align: right">338.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.53%</td>
    <td style="white-space: nowrap; text-align: right">327.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">544.06 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse stale capture</td>
    <td style="white-space: nowrap; text-align: right">2.18 K</td>
    <td style="white-space: nowrap; text-align: right">458.56 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;19.40%</td>
    <td style="white-space: nowrap; text-align: right">461.17 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">790.80 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret sample</td>
    <td style="white-space: nowrap; text-align: right">2.14 K</td>
    <td style="white-space: nowrap; text-align: right">466.98 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;17.93%</td>
    <td style="white-space: nowrap; text-align: right">447.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">901.02 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret missing sentinel</td>
    <td style="white-space: nowrap; text-align: right">2.11 K</td>
    <td style="white-space: nowrap; text-align: right">474.62 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;19.11%</td>
    <td style="white-space: nowrap; text-align: right">443.85 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">856.63 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">17.70 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">compile with capture</td>
    <td style="white-space: nowrap; text-align: right">2.96 K</td>
    <td style="white-space: nowrap; text-align: right">5.99x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse stale capture</td>
    <td style="white-space: nowrap; text-align: right">2.18 K</td>
    <td style="white-space: nowrap; text-align: right">8.12x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret sample</td>
    <td style="white-space: nowrap; text-align: right">2.14 K</td>
    <td style="white-space: nowrap; text-align: right">8.26x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret missing sentinel</td>
    <td style="white-space: nowrap; text-align: right">2.11 K</td>
    <td style="white-space: nowrap; text-align: right">8.4x</td>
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
    <td style="white-space: nowrap">refuse stale capture</td>
    <td style="white-space: nowrap">630.42 KB</td>
    <td>8.67x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">interpret sample</td>
    <td style="white-space: nowrap">704.55 KB</td>
    <td>9.69x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">interpret missing sentinel</td>
    <td style="white-space: nowrap">690.47 KB</td>
    <td>9.49x</td>
  </tr>
</table>