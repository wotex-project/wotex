# Local admission and lifecycle values

Each operation uses an already parsed trusted BEAM descriptor with a single
registration, a synthetic local deployment pin and an empty configuration.
The refused policy differs only in its security decision. The start
transition records a consumer observation without launching a process.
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
    <td style="white-space: nowrap; text-align: right">303.21 K</td>
    <td style="white-space: nowrap; text-align: right">3.30 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;425.15%</td>
    <td style="white-space: nowrap; text-align: right">2.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">5.38 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">bind configuration</td>
    <td style="white-space: nowrap; text-align: right">18.89 K</td>
    <td style="white-space: nowrap; text-align: right">52.93 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.92%</td>
    <td style="white-space: nowrap; text-align: right">51.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">74.08 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit</td>
    <td style="white-space: nowrap; text-align: right">15.41 K</td>
    <td style="white-space: nowrap; text-align: right">64.89 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.43%</td>
    <td style="white-space: nowrap; text-align: right">63.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">83.08 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse revoked policy</td>
    <td style="white-space: nowrap; text-align: right">10.00 K</td>
    <td style="white-space: nowrap; text-align: right">100.03 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.83%</td>
    <td style="white-space: nowrap; text-align: right">99.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">121.05 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">revalidate</td>
    <td style="white-space: nowrap; text-align: right">9.39 K</td>
    <td style="white-space: nowrap; text-align: right">106.49 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.46%</td>
    <td style="white-space: nowrap; text-align: right">106.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">128.03 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">303.21 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">bind configuration</td>
    <td style="white-space: nowrap; text-align: right">18.89 K</td>
    <td style="white-space: nowrap; text-align: right">16.05x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit</td>
    <td style="white-space: nowrap; text-align: right">15.41 K</td>
    <td style="white-space: nowrap; text-align: right">19.67x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse revoked policy</td>
    <td style="white-space: nowrap; text-align: right">10.00 K</td>
    <td style="white-space: nowrap; text-align: right">30.33x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">revalidate</td>
    <td style="white-space: nowrap; text-align: right">9.39 K</td>
    <td style="white-space: nowrap; text-align: right">32.29x</td>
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
</table>