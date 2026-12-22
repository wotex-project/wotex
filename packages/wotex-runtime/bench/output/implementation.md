# Local admission and lifecycle values

Admission and lifecycle use a parsed trusted BEAM descriptor with a single
registration, a synthetic local deployment pin and an empty configuration.
The refused policy differs only in its security decision. The start
transition records a consumer observation without launching a process.
The switch uses two ready generations. The encoder uses a synthetic
process-codec plan and empty metadata to frame the maximum raw input.
Measurements exclude artifact verification, external policy and I/O.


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
    <td style="white-space: nowrap">record start</td>
    <td style="white-space: nowrap; text-align: right">287.83 K</td>
    <td style="white-space: nowrap; text-align: right">3.47 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;574.35%</td>
    <td style="white-space: nowrap; text-align: right">2.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">5.38 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">bind configuration</td>
    <td style="white-space: nowrap; text-align: right">19.69 K</td>
    <td style="white-space: nowrap; text-align: right">50.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.56%</td>
    <td style="white-space: nowrap; text-align: right">49.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">61.13 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit</td>
    <td style="white-space: nowrap; text-align: right">15.18 K</td>
    <td style="white-space: nowrap; text-align: right">65.89 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.05%</td>
    <td style="white-space: nowrap; text-align: right">65.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">80.49 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse revoked policy</td>
    <td style="white-space: nowrap; text-align: right">9.54 K</td>
    <td style="white-space: nowrap; text-align: right">104.87 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.27%</td>
    <td style="white-space: nowrap; text-align: right">104.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">117.46 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">revalidate</td>
    <td style="white-space: nowrap; text-align: right">9.15 K</td>
    <td style="white-space: nowrap; text-align: right">109.24 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5.92%</td>
    <td style="white-space: nowrap; text-align: right">108.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">130 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">switch ready generations</td>
    <td style="white-space: nowrap; text-align: right">4.62 K</td>
    <td style="white-space: nowrap; text-align: right">216.51 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5.23%</td>
    <td style="white-space: nowrap; text-align: right">214.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">259.23 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode 65,536 input bytes</td>
    <td style="white-space: nowrap; text-align: right">2.18 K</td>
    <td style="white-space: nowrap; text-align: right">457.85 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.59%</td>
    <td style="white-space: nowrap; text-align: right">456.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">492.19 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">record start</td>
    <td style="white-space: nowrap;text-align: right">287.83 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">bind configuration</td>
    <td style="white-space: nowrap; text-align: right">19.69 K</td>
    <td style="white-space: nowrap; text-align: right">14.62x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit</td>
    <td style="white-space: nowrap; text-align: right">15.18 K</td>
    <td style="white-space: nowrap; text-align: right">18.97x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse revoked policy</td>
    <td style="white-space: nowrap; text-align: right">9.54 K</td>
    <td style="white-space: nowrap; text-align: right">30.18x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">revalidate</td>
    <td style="white-space: nowrap; text-align: right">9.15 K</td>
    <td style="white-space: nowrap; text-align: right">31.44x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">switch ready generations</td>
    <td style="white-space: nowrap; text-align: right">4.62 K</td>
    <td style="white-space: nowrap; text-align: right">62.32x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode 65,536 input bytes</td>
    <td style="white-space: nowrap; text-align: right">2.18 K</td>
    <td style="white-space: nowrap; text-align: right">131.78x</td>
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
    <td style="white-space: nowrap">record start</td>
    <td style="white-space: nowrap">2.65 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">bind configuration</td>
    <td style="white-space: nowrap">58.20 KB</td>
    <td>21.98x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">admit</td>
    <td style="white-space: nowrap">77.60 KB</td>
    <td>29.3x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">refuse revoked policy</td>
    <td style="white-space: nowrap">120.63 KB</td>
    <td>45.55x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">revalidate</td>
    <td style="white-space: nowrap">131.73 KB</td>
    <td>49.74x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">switch ready generations</td>
    <td style="white-space: nowrap">251.83 KB</td>
    <td>95.09x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode 65,536 input bytes</td>
    <td style="white-space: nowrap">72.70 KB</td>
    <td>27.45x</td>
  </tr>
</table>