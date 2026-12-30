# OPC UA Method validation and Runtime transport

Each request revalidates the Thing Description, explicit route, Form,
wire types and input DataSchema. An accepted request also checks the
NamespaceArray and projects a bounded Int32 output from an in-process
client. There is no network, native worker or secure channel in this benchmark.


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



__Input: Double operands with decimal steps__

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
    <td style="white-space: nowrap">accepted Method</td>
    <td style="white-space: nowrap; text-align: right">12.41 K</td>
    <td style="white-space: nowrap; text-align: right">80.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;28.08%</td>
    <td style="white-space: nowrap; text-align: right">76.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">166.63 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">input outside DataSchema</td>
    <td style="white-space: nowrap; text-align: right">10.66 K</td>
    <td style="white-space: nowrap; text-align: right">93.84 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;30.54%</td>
    <td style="white-space: nowrap; text-align: right">82.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">191.52 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">accepted Method</td>
    <td style="white-space: nowrap;text-align: right">12.41 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">input outside DataSchema</td>
    <td style="white-space: nowrap; text-align: right">10.66 K</td>
    <td style="white-space: nowrap; text-align: right">1.16x</td>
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
    <td style="white-space: nowrap">accepted Method</td>
    <td style="white-space: nowrap">142.71 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">input outside DataSchema</td>
    <td style="white-space: nowrap">140.85 KB</td>
    <td>0.99x</td>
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
    <td style="white-space: nowrap">accepted Method</td>
    <td style="white-space: nowrap">19.30 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">input outside DataSchema</td>
    <td style="white-space: nowrap">18.91 K</td>
    <td>0.98x</td>
  </tr>
</table>


__Input: Int32 operands__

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
    <td style="white-space: nowrap">input outside DataSchema</td>
    <td style="white-space: nowrap; text-align: right">12.63 K</td>
    <td style="white-space: nowrap; text-align: right">79.18 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;26.37%</td>
    <td style="white-space: nowrap; text-align: right">72.71 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">177.66 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">accepted Method</td>
    <td style="white-space: nowrap; text-align: right">11.49 K</td>
    <td style="white-space: nowrap; text-align: right">87.01 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;29.71%</td>
    <td style="white-space: nowrap; text-align: right">76 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">185.75 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">input outside DataSchema</td>
    <td style="white-space: nowrap;text-align: right">12.63 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">accepted Method</td>
    <td style="white-space: nowrap; text-align: right">11.49 K</td>
    <td style="white-space: nowrap; text-align: right">1.1x</td>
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
    <td style="white-space: nowrap">input outside DataSchema</td>
    <td style="white-space: nowrap">139.59 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">accepted Method</td>
    <td style="white-space: nowrap">141.06 KB</td>
    <td>1.01x</td>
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
    <td style="white-space: nowrap">input outside DataSchema</td>
    <td style="white-space: nowrap">18.69 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">accepted Method</td>
    <td style="white-space: nowrap">19.07 K</td>
    <td>1.02x</td>
  </tr>
</table>