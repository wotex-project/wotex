# Thread software case accounting

Decode ExUnit case lines and check the required inventory, including
a duplicate of the first case at the end of the stream. Normal-suite
inputs include synthetic passing tests outside the required inventory.
These measurements exclude time spent running a simulator.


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
    <td style="white-space: nowrap">4</td>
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



__Input: eight Joiner cases__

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
    <td style="white-space: nowrap">accepted suite</td>
    <td style="white-space: nowrap; text-align: right">151.49 K</td>
    <td style="white-space: nowrap; text-align: right">6.60 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;59.61%</td>
    <td style="white-space: nowrap; text-align: right">6.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">9.33 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">one duplicate result</td>
    <td style="white-space: nowrap; text-align: right">120.50 K</td>
    <td style="white-space: nowrap; text-align: right">8.30 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;52.69%</td>
    <td style="white-space: nowrap; text-align: right">6.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">21.75 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">accepted suite</td>
    <td style="white-space: nowrap;text-align: right">151.49 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">one duplicate result</td>
    <td style="white-space: nowrap; text-align: right">120.50 K</td>
    <td style="white-space: nowrap; text-align: right">1.26x</td>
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
    <td style="white-space: nowrap">accepted suite</td>
    <td style="white-space: nowrap">7.63 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">one duplicate result</td>
    <td style="white-space: nowrap">8.42 KB</td>
    <td>1.1x</td>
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
    <td style="white-space: nowrap">accepted suite</td>
    <td style="white-space: nowrap">1.74 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">one duplicate result</td>
    <td style="white-space: nowrap">1.93 K</td>
    <td>1.11x</td>
  </tr>
</table>


__Input: normal inventory with 230 additional tests__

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
    <td style="white-space: nowrap">accepted suite</td>
    <td style="white-space: nowrap; text-align: right">4.72 K</td>
    <td style="white-space: nowrap; text-align: right">211.97 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;16.26%</td>
    <td style="white-space: nowrap; text-align: right">203.81 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">315.96 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">one duplicate result</td>
    <td style="white-space: nowrap; text-align: right">4.58 K</td>
    <td style="white-space: nowrap; text-align: right">218.37 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;17.79%</td>
    <td style="white-space: nowrap; text-align: right">207.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">330.17 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">accepted suite</td>
    <td style="white-space: nowrap;text-align: right">4.72 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">one duplicate result</td>
    <td style="white-space: nowrap; text-align: right">4.58 K</td>
    <td style="white-space: nowrap; text-align: right">1.03x</td>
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
    <td style="white-space: nowrap">accepted suite</td>
    <td style="white-space: nowrap">264.04 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">one duplicate result</td>
    <td style="white-space: nowrap">265.08 KB</td>
    <td>1.0x</td>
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
    <td style="white-space: nowrap">accepted suite</td>
    <td style="white-space: nowrap">38.96 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">one duplicate result</td>
    <td style="white-space: nowrap">39.15 K</td>
    <td>1.0x</td>
  </tr>
</table>