# Thing Description parsing, validation and encoding

`Wotex.ThingDescription` over synthetic Thing Descriptions with one, 24 and
240 Properties plus a third as many Actions and Events, each with one Form.
Parsing includes bounded JSON admission with the default limits.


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



__Input: 1 affordance__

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
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap; text-align: right">226.84 K</td>
    <td style="white-space: nowrap; text-align: right">4.41 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;218.07%</td>
    <td style="white-space: nowrap; text-align: right">3.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">24.38 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap; text-align: right">212.25 K</td>
    <td style="white-space: nowrap; text-align: right">4.71 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;125.46%</td>
    <td style="white-space: nowrap; text-align: right">4.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">6.96 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap; text-align: right">31.29 K</td>
    <td style="white-space: nowrap; text-align: right">31.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;20.89%</td>
    <td style="white-space: nowrap; text-align: right">29.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">55.67 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap; text-align: right">27.85 K</td>
    <td style="white-space: nowrap; text-align: right">35.90 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;24.80%</td>
    <td style="white-space: nowrap; text-align: right">34.17 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">69.16 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap;text-align: right">226.84 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap; text-align: right">212.25 K</td>
    <td style="white-space: nowrap; text-align: right">1.07x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap; text-align: right">31.29 K</td>
    <td style="white-space: nowrap; text-align: right">7.25x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap; text-align: right">27.85 K</td>
    <td style="white-space: nowrap; text-align: right">8.14x</td>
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
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap">12.95 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap">10.86 KB</td>
    <td>0.84x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap">67.42 KB</td>
    <td>5.21x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap">78.20 KB</td>
    <td>6.04x</td>
  </tr>
</table>



__Input: 24 affordances__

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
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap; text-align: right">18.19 K</td>
    <td style="white-space: nowrap; text-align: right">54.99 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.69%</td>
    <td style="white-space: nowrap; text-align: right">54.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">76.52 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap; text-align: right">12.38 K</td>
    <td style="white-space: nowrap; text-align: right">80.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.06%</td>
    <td style="white-space: nowrap; text-align: right">77.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">128.58 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap; text-align: right">3.21 K</td>
    <td style="white-space: nowrap; text-align: right">311.91 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.65%</td>
    <td style="white-space: nowrap; text-align: right">305.71 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">459.21 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap; text-align: right">2.48 K</td>
    <td style="white-space: nowrap; text-align: right">403.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;15.33%</td>
    <td style="white-space: nowrap; text-align: right">381.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">660.67 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap;text-align: right">18.19 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap; text-align: right">12.38 K</td>
    <td style="white-space: nowrap; text-align: right">1.47x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap; text-align: right">3.21 K</td>
    <td style="white-space: nowrap; text-align: right">5.67x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap; text-align: right">2.48 K</td>
    <td style="white-space: nowrap; text-align: right">7.35x</td>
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
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap">217.48 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap">189.73 KB</td>
    <td>0.87x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap">711.98 KB</td>
    <td>3.27x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap">906.16 KB</td>
    <td>4.17x</td>
  </tr>
</table>



__Input: 240 affordances__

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
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap; text-align: right">1.56 K</td>
    <td style="white-space: nowrap; text-align: right">0.64 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.18%</td>
    <td style="white-space: nowrap; text-align: right">0.62 ms</td>
    <td style="white-space: nowrap; text-align: right">0.91 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap; text-align: right">1.04 K</td>
    <td style="white-space: nowrap; text-align: right">0.96 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;15.98%</td>
    <td style="white-space: nowrap; text-align: right">0.89 ms</td>
    <td style="white-space: nowrap; text-align: right">1.39 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap; text-align: right">0.39 K</td>
    <td style="white-space: nowrap; text-align: right">2.59 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.27%</td>
    <td style="white-space: nowrap; text-align: right">2.55 ms</td>
    <td style="white-space: nowrap; text-align: right">3.22 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap; text-align: right">0.27 K</td>
    <td style="white-space: nowrap; text-align: right">3.65 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.08%</td>
    <td style="white-space: nowrap; text-align: right">3.50 ms</td>
    <td style="white-space: nowrap; text-align: right">5.58 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap;text-align: right">1.56 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap; text-align: right">1.04 K</td>
    <td style="white-space: nowrap; text-align: right">1.49x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap; text-align: right">0.39 K</td>
    <td style="white-space: nowrap; text-align: right">4.02x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap; text-align: right">0.27 K</td>
    <td style="white-space: nowrap; text-align: right">5.67x</td>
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
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap">2.08 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap">1.82 MB</td>
    <td>0.88x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap">6.56 MB</td>
    <td>3.16x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap">8.39 MB</td>
    <td>4.04x</td>
  </tr>
</table>