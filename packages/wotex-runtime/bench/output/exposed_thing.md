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
    <td style="white-space: nowrap; text-align: right">14.81 M</td>
    <td style="white-space: nowrap; text-align: right">67.52 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1339.39%</td>
    <td style="white-space: nowrap; text-align: right">58.40 ns</td>
    <td style="white-space: nowrap; text-align: right">95.90 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">10.39 M</td>
    <td style="white-space: nowrap; text-align: right">96.28 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5353.19%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">10.25 M</td>
    <td style="white-space: nowrap; text-align: right">97.56 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1746.77%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.0183 M</td>
    <td style="white-space: nowrap; text-align: right">54573.22 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.66%</td>
    <td style="white-space: nowrap; text-align: right">53750 ns</td>
    <td style="white-space: nowrap; text-align: right">67206.36 ns</td>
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
    <td style="white-space: nowrap;text-align: right">14.81 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">10.39 M</td>
    <td style="white-space: nowrap; text-align: right">1.43x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">10.25 M</td>
    <td style="white-space: nowrap; text-align: right">1.44x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.0183 M</td>
    <td style="white-space: nowrap; text-align: right">808.24x</td>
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
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">11.18 M</td>
    <td style="white-space: nowrap; text-align: right">89.44 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5826.90%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap; text-align: right">7.76 M</td>
    <td style="white-space: nowrap; text-align: right">128.86 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3257.01%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">3.22 M</td>
    <td style="white-space: nowrap; text-align: right">310.08 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1631.64%</td>
    <td style="white-space: nowrap; text-align: right">292 ns</td>
    <td style="white-space: nowrap; text-align: right">375 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00431 M</td>
    <td style="white-space: nowrap; text-align: right">231792.31 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.04%</td>
    <td style="white-space: nowrap; text-align: right">233250 ns</td>
    <td style="white-space: nowrap; text-align: right">279348.11 ns</td>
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
    <td style="white-space: nowrap;text-align: right">11.18 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap; text-align: right">7.76 M</td>
    <td style="white-space: nowrap; text-align: right">1.44x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">3.22 M</td>
    <td style="white-space: nowrap; text-align: right">3.47x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00431 M</td>
    <td style="white-space: nowrap; text-align: right">2591.62x</td>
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
    <td style="white-space: nowrap">596024 B</td>
    <td>8278.11x</td>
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
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap; text-align: right">10.24 M</td>
    <td style="white-space: nowrap; text-align: right">97.68 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;922.36%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">9.38 M</td>
    <td style="white-space: nowrap; text-align: right">106.63 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4703.09%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">167 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">8.09 M</td>
    <td style="white-space: nowrap; text-align: right">123.63 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2532.25%</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
    <td style="white-space: nowrap; text-align: right">167 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00054 M</td>
    <td style="white-space: nowrap; text-align: right">1846621.16 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.97%</td>
    <td style="white-space: nowrap; text-align: right">1845250 ns</td>
    <td style="white-space: nowrap; text-align: right">2045598.58 ns</td>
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
    <td style="white-space: nowrap;text-align: right">10.24 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">9.38 M</td>
    <td style="white-space: nowrap; text-align: right">1.09x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">8.09 M</td>
    <td style="white-space: nowrap; text-align: right">1.27x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00054 M</td>
    <td style="white-space: nowrap; text-align: right">18904.79x</td>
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
    <td style="white-space: nowrap">4966976.86 B</td>
    <td>38804.51x</td>
  </tr>
</table>