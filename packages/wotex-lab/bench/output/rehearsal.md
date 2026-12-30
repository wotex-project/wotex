# Capability rehearsal

Each call validates the plan and replays immutable input from time zero.
The seven-event trace includes an ambiguous reply and independent feedback.
The 128-event traces add a run of sensor readings and either complete or
reject the last value. Inputs are prepared outside the timed function.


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
    <td style="white-space: nowrap">review, missing reply and feedback</td>
    <td style="white-space: nowrap; text-align: right">105.60 K</td>
    <td style="white-space: nowrap; text-align: right">9.47 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;318.42%</td>
    <td style="white-space: nowrap; text-align: right">7.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">46.29 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">full trace</td>
    <td style="white-space: nowrap; text-align: right">29.31 K</td>
    <td style="white-space: nowrap; text-align: right">34.12 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.85%</td>
    <td style="white-space: nowrap; text-align: right">33.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">55.58 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">invalid final sample</td>
    <td style="white-space: nowrap; text-align: right">29.20 K</td>
    <td style="white-space: nowrap; text-align: right">34.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;16.00%</td>
    <td style="white-space: nowrap; text-align: right">33.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">57.75 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">review, missing reply and feedback</td>
    <td style="white-space: nowrap;text-align: right">105.60 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">full trace</td>
    <td style="white-space: nowrap; text-align: right">29.31 K</td>
    <td style="white-space: nowrap; text-align: right">3.6x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">invalid final sample</td>
    <td style="white-space: nowrap; text-align: right">29.20 K</td>
    <td style="white-space: nowrap; text-align: right">3.62x</td>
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
    <td style="white-space: nowrap">review, missing reply and feedback</td>
    <td style="white-space: nowrap">7.84 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">full trace</td>
    <td style="white-space: nowrap">70.78 KB</td>
    <td>9.02x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">invalid final sample</td>
    <td style="white-space: nowrap">67.03 KB</td>
    <td>8.55x</td>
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
    <td style="white-space: nowrap">review, missing reply and feedback</td>
    <td style="white-space: nowrap">0.58 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">full trace</td>
    <td style="white-space: nowrap">5.27 K</td>
    <td>9.13x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">invalid final sample</td>
    <td style="white-space: nowrap">5.23 K</td>
    <td>9.06x</td>
  </tr>
</table>