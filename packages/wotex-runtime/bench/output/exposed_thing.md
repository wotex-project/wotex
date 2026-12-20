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
    <td style="white-space: nowrap; text-align: right">15.97 M</td>
    <td style="white-space: nowrap; text-align: right">62.60 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1782.10%</td>
    <td style="white-space: nowrap; text-align: right">58.30 ns</td>
    <td style="white-space: nowrap; text-align: right">75 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">12.91 M</td>
    <td style="white-space: nowrap; text-align: right">77.44 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;976.91%</td>
    <td style="white-space: nowrap; text-align: right">75 ns</td>
    <td style="white-space: nowrap; text-align: right">91.70 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">10.95 M</td>
    <td style="white-space: nowrap; text-align: right">91.30 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5073.64%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.0205 M</td>
    <td style="white-space: nowrap; text-align: right">48783.06 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.17%</td>
    <td style="white-space: nowrap; text-align: right">48000 ns</td>
    <td style="white-space: nowrap; text-align: right">61916 ns</td>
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
    <td style="white-space: nowrap;text-align: right">15.97 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">12.91 M</td>
    <td style="white-space: nowrap; text-align: right">1.24x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">10.95 M</td>
    <td style="white-space: nowrap; text-align: right">1.46x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.0205 M</td>
    <td style="white-space: nowrap; text-align: right">779.26x</td>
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
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap">104 B</td>
    <td>0.81x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap">72 B</td>
    <td>0.56x</td>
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
    <td style="white-space: nowrap; text-align: right">12.12 M</td>
    <td style="white-space: nowrap; text-align: right">82.51 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5457.81%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">11.16 M</td>
    <td style="white-space: nowrap; text-align: right">89.64 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6086.96%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">3.41 M</td>
    <td style="white-space: nowrap; text-align: right">293.25 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1800.24%</td>
    <td style="white-space: nowrap; text-align: right">291 ns</td>
    <td style="white-space: nowrap; text-align: right">375 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00458 M</td>
    <td style="white-space: nowrap; text-align: right">218270.62 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.16%</td>
    <td style="white-space: nowrap; text-align: right">216041 ns</td>
    <td style="white-space: nowrap; text-align: right">270819.06 ns</td>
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
    <td style="white-space: nowrap;text-align: right">12.12 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">11.16 M</td>
    <td style="white-space: nowrap; text-align: right">1.09x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">3.41 M</td>
    <td style="white-space: nowrap; text-align: right">3.55x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00458 M</td>
    <td style="white-space: nowrap; text-align: right">2645.4x</td>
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
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap; text-align: right">10.57 M</td>
    <td style="white-space: nowrap; text-align: right">94.61 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2131.47%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">10.09 M</td>
    <td style="white-space: nowrap; text-align: right">99.07 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4919.36%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">8.68 M</td>
    <td style="white-space: nowrap; text-align: right">115.25 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2508.75%</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
    <td style="white-space: nowrap; text-align: right">167 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00061 M</td>
    <td style="white-space: nowrap; text-align: right">1644058.65 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.79%</td>
    <td style="white-space: nowrap; text-align: right">1644084 ns</td>
    <td style="white-space: nowrap; text-align: right">1773306.58 ns</td>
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
    <td style="white-space: nowrap;text-align: right">10.57 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">10.09 M</td>
    <td style="white-space: nowrap; text-align: right">1.05x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">8.68 M</td>
    <td style="white-space: nowrap; text-align: right">1.22x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00061 M</td>
    <td style="white-space: nowrap; text-align: right">17377.59x</td>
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
    <td style="white-space: nowrap">4966981.51 B</td>
    <td>38804.54x</td>
  </tr>
</table>