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
    <td style="white-space: nowrap; text-align: right">9.41 K</td>
    <td style="white-space: nowrap; text-align: right">106.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.27%</td>
    <td style="white-space: nowrap; text-align: right">104.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">136.26 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">compile with capture</td>
    <td style="white-space: nowrap; text-align: right">1.16 K</td>
    <td style="white-space: nowrap; text-align: right">859.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.22%</td>
    <td style="white-space: nowrap; text-align: right">856.81 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">939.46 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse stale capture</td>
    <td style="white-space: nowrap; text-align: right">1.01 K</td>
    <td style="white-space: nowrap; text-align: right">991.28 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.84%</td>
    <td style="white-space: nowrap; text-align: right">992.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1089.56 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret missing sentinel</td>
    <td style="white-space: nowrap; text-align: right">0.85 K</td>
    <td style="white-space: nowrap; text-align: right">1172.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.60%</td>
    <td style="white-space: nowrap; text-align: right">1172.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1260.61 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret sample</td>
    <td style="white-space: nowrap; text-align: right">0.83 K</td>
    <td style="white-space: nowrap; text-align: right">1209.48 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.58%</td>
    <td style="white-space: nowrap; text-align: right">1209.60 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1374.40 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">9.41 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">compile with capture</td>
    <td style="white-space: nowrap; text-align: right">1.16 K</td>
    <td style="white-space: nowrap; text-align: right">8.09x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse stale capture</td>
    <td style="white-space: nowrap; text-align: right">1.01 K</td>
    <td style="white-space: nowrap; text-align: right">9.33x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret missing sentinel</td>
    <td style="white-space: nowrap; text-align: right">0.85 K</td>
    <td style="white-space: nowrap; text-align: right">11.03x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">interpret sample</td>
    <td style="white-space: nowrap; text-align: right">0.83 K</td>
    <td style="white-space: nowrap; text-align: right">11.38x</td>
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
    <td style="white-space: nowrap">0.166 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">compile with capture</td>
    <td style="white-space: nowrap">1.33 MB</td>
    <td>8.03x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">refuse stale capture</td>
    <td style="white-space: nowrap">1.48 MB</td>
    <td>8.92x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">interpret missing sentinel</td>
    <td style="white-space: nowrap">1.77 MB</td>
    <td>10.64x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">interpret sample</td>
    <td style="white-space: nowrap">1.79 MB</td>
    <td>10.78x</td>
  </tr>
</table>