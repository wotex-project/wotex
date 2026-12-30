# One routine from source to proposal

The routine from the package README: a fan starts when a room passes 26 degrees.
Each report is checked in full, including the compiled program that the caller
supplies. Sending the Action is not part of the measurement.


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
    <td style="white-space: nowrap">5 s</td>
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
    <td style="white-space: nowrap">compile a routine</td>
    <td style="white-space: nowrap; text-align: right">1.57 K</td>
    <td style="white-space: nowrap; text-align: right">637.06 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;19.91%</td>
    <td style="white-space: nowrap; text-align: right">625.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1020.13 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">report without a trigger</td>
    <td style="white-space: nowrap; text-align: right">1.21 K</td>
    <td style="white-space: nowrap; text-align: right">826.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;15.30%</td>
    <td style="white-space: nowrap; text-align: right">809.85 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1173.46 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">report that proposes an Action</td>
    <td style="white-space: nowrap; text-align: right">1.19 K</td>
    <td style="white-space: nowrap; text-align: right">840.06 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;17.81%</td>
    <td style="white-space: nowrap; text-align: right">835.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1218.67 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">compile a routine</td>
    <td style="white-space: nowrap;text-align: right">1.57 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">report without a trigger</td>
    <td style="white-space: nowrap; text-align: right">1.21 K</td>
    <td style="white-space: nowrap; text-align: right">1.3x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">report that proposes an Action</td>
    <td style="white-space: nowrap; text-align: right">1.19 K</td>
    <td style="white-space: nowrap; text-align: right">1.32x</td>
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
    <td style="white-space: nowrap">compile a routine</td>
    <td style="white-space: nowrap">761.51 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">report without a trigger</td>
    <td style="white-space: nowrap">962.82 KB</td>
    <td>1.26x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">report that proposes an Action</td>
    <td style="white-space: nowrap">1008.75 KB</td>
    <td>1.32x</td>
  </tr>
</table>