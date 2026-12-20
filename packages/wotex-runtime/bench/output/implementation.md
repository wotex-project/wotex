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
    <td style="white-space: nowrap; text-align: right">287.73 K</td>
    <td style="white-space: nowrap; text-align: right">3.48 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;453.87%</td>
    <td style="white-space: nowrap; text-align: right">2.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">5.33 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">bind configuration</td>
    <td style="white-space: nowrap; text-align: right">19.82 K</td>
    <td style="white-space: nowrap; text-align: right">50.45 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.07%</td>
    <td style="white-space: nowrap; text-align: right">50.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">59.92 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit</td>
    <td style="white-space: nowrap; text-align: right">14.99 K</td>
    <td style="white-space: nowrap; text-align: right">66.73 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.53%</td>
    <td style="white-space: nowrap; text-align: right">66.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">80.08 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse revoked policy</td>
    <td style="white-space: nowrap; text-align: right">9.47 K</td>
    <td style="white-space: nowrap; text-align: right">105.55 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.39%</td>
    <td style="white-space: nowrap; text-align: right">105.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">119.83 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">revalidate</td>
    <td style="white-space: nowrap; text-align: right">8.88 K</td>
    <td style="white-space: nowrap; text-align: right">112.64 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.39%</td>
    <td style="white-space: nowrap; text-align: right">111.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">127.63 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">switch ready generations</td>
    <td style="white-space: nowrap; text-align: right">4.60 K</td>
    <td style="white-space: nowrap; text-align: right">217.44 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5.58%</td>
    <td style="white-space: nowrap; text-align: right">216.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">240.56 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode 65,536 input bytes</td>
    <td style="white-space: nowrap; text-align: right">2.21 K</td>
    <td style="white-space: nowrap; text-align: right">452.53 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1.51%</td>
    <td style="white-space: nowrap; text-align: right">451.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">475.74 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">287.73 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">bind configuration</td>
    <td style="white-space: nowrap; text-align: right">19.82 K</td>
    <td style="white-space: nowrap; text-align: right">14.52x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit</td>
    <td style="white-space: nowrap; text-align: right">14.99 K</td>
    <td style="white-space: nowrap; text-align: right">19.2x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse revoked policy</td>
    <td style="white-space: nowrap; text-align: right">9.47 K</td>
    <td style="white-space: nowrap; text-align: right">30.37x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">revalidate</td>
    <td style="white-space: nowrap; text-align: right">8.88 K</td>
    <td style="white-space: nowrap; text-align: right">32.41x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">switch ready generations</td>
    <td style="white-space: nowrap; text-align: right">4.60 K</td>
    <td style="white-space: nowrap; text-align: right">62.57x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode 65,536 input bytes</td>
    <td style="white-space: nowrap; text-align: right">2.21 K</td>
    <td style="white-space: nowrap; text-align: right">130.21x</td>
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