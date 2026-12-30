# Directory page validation

`Wotex.Directory.Page.validate/3` checks the reply to a request for 200 entries.
Each entry has four Properties. Valid pages require full Thing Description
validation. A length or ordering failure stops at the structural check.
This measures validation of an existing reply and excludes repository work.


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
    <td style="white-space: nowrap">4 s</td>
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
    <td style="white-space: nowrap">reject one excess entry</td>
    <td style="white-space: nowrap; text-align: right">492.42 K</td>
    <td style="white-space: nowrap; text-align: right">2.03 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;448.43%</td>
    <td style="white-space: nowrap; text-align: right">1.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2.83 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">reject repeated identifier at end</td>
    <td style="white-space: nowrap; text-align: right">469.92 K</td>
    <td style="white-space: nowrap; text-align: right">2.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;406.95%</td>
    <td style="white-space: nowrap; text-align: right">1.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2.75 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate full page</td>
    <td style="white-space: nowrap; text-align: right">0.0866 K</td>
    <td style="white-space: nowrap; text-align: right">11544.04 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.10%</td>
    <td style="white-space: nowrap; text-align: right">11308.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">18688.26 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">reject one excess entry</td>
    <td style="white-space: nowrap;text-align: right">492.42 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">reject repeated identifier at end</td>
    <td style="white-space: nowrap; text-align: right">469.92 K</td>
    <td style="white-space: nowrap; text-align: right">1.05x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate full page</td>
    <td style="white-space: nowrap; text-align: right">0.0866 K</td>
    <td style="white-space: nowrap; text-align: right">5684.49x</td>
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
    <td style="white-space: nowrap">reject one excess entry</td>
    <td style="white-space: nowrap">320 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">reject repeated identifier at end</td>
    <td style="white-space: nowrap">320 B</td>
    <td>1.0x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate full page</td>
    <td style="white-space: nowrap">23749488 B</td>
    <td>74217.15x</td>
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
    <td style="white-space: nowrap">reject one excess entry</td>
    <td style="white-space: nowrap">253</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">reject repeated identifier at end</td>
    <td style="white-space: nowrap">252</td>
    <td>1.0x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate full page</td>
    <td style="white-space: nowrap">3077131</td>
    <td>12162.57x</td>
  </tr>
</table>