# ExposedThing construction and dispatch

`Wotex.Runtime.ExposedThing` over the Thing Descriptions of the
ConsumedThing benchmark, with a `readproperty` handler for every Property,
an `invokeaction` handler and a Thing-level `readallproperties` handler.
Construction includes Thing Description and handler validation. Dispatch
checks the declared operation and Interaction Affordance (or top-level
Form) and calls a handler that returns at once.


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



__Input: 1 Property__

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
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap; text-align: right">12.44 M</td>
    <td style="white-space: nowrap; text-align: right">80.41 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1482.53%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">166 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">10.37 M</td>
    <td style="white-space: nowrap; text-align: right">96.48 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4981.16%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">10.21 M</td>
    <td style="white-space: nowrap; text-align: right">97.97 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1548.34%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">167 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.0189 M</td>
    <td style="white-space: nowrap; text-align: right">52843.71 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.49%</td>
    <td style="white-space: nowrap; text-align: right">52417 ns</td>
    <td style="white-space: nowrap; text-align: right">62000 ns</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap;text-align: right">12.44 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">10.37 M</td>
    <td style="white-space: nowrap; text-align: right">1.2x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">10.21 M</td>
    <td style="white-space: nowrap; text-align: right">1.22x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.0189 M</td>
    <td style="white-space: nowrap; text-align: right">657.18x</td>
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
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap">128 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap">72 B</td>
    <td>0.56x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap">104 B</td>
    <td>0.81x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap">132704 B</td>
    <td>1036.75x</td>
  </tr>
</table>



__Input: 24 Properties__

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
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap; text-align: right">11.98 M</td>
    <td style="white-space: nowrap; text-align: right">83.49 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4955.29%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">10.56 M</td>
    <td style="white-space: nowrap; text-align: right">94.73 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5822.21%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">166 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">3.21 M</td>
    <td style="white-space: nowrap; text-align: right">311.94 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1738.34%</td>
    <td style="white-space: nowrap; text-align: right">292 ns</td>
    <td style="white-space: nowrap; text-align: right">375 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00446 M</td>
    <td style="white-space: nowrap; text-align: right">224373.91 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.81%</td>
    <td style="white-space: nowrap; text-align: right">223084 ns</td>
    <td style="white-space: nowrap; text-align: right">262483.40 ns</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap;text-align: right">11.98 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">10.56 M</td>
    <td style="white-space: nowrap; text-align: right">1.13x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">3.21 M</td>
    <td style="white-space: nowrap; text-align: right">3.74x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00446 M</td>
    <td style="white-space: nowrap; text-align: right">2687.47x</td>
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
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap">128 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap">72 B</td>
    <td>0.56x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap">104 B</td>
    <td>0.81x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap">596024 B</td>
    <td>4656.44x</td>
  </tr>
</table>



__Input: 240 Properties__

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
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">15.67 M</td>
    <td style="white-space: nowrap; text-align: right">63.83 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1517.05%</td>
    <td style="white-space: nowrap; text-align: right">58.30 ns</td>
    <td style="white-space: nowrap; text-align: right">75 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap; text-align: right">10.45 M</td>
    <td style="white-space: nowrap; text-align: right">95.68 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2114.52%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">8.48 M</td>
    <td style="white-space: nowrap; text-align: right">117.92 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2468.51%</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
    <td style="white-space: nowrap; text-align: right">167 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00058 M</td>
    <td style="white-space: nowrap; text-align: right">1710203.05 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.33%</td>
    <td style="white-space: nowrap; text-align: right">1703437.50 ns</td>
    <td style="white-space: nowrap; text-align: right">1847489.40 ns</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap;text-align: right">15.67 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap; text-align: right">10.45 M</td>
    <td style="white-space: nowrap; text-align: right">1.5x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">8.48 M</td>
    <td style="white-space: nowrap; text-align: right">1.85x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00058 M</td>
    <td style="white-space: nowrap; text-align: right">26793.32x</td>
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
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap">72 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap">128 B</td>
    <td>1.78x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap">104 B</td>
    <td>1.44x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap">4966981.47 B</td>
    <td>68985.85x</td>
  </tr>
</table>