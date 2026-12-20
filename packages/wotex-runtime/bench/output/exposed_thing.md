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
    <td style="white-space: nowrap; text-align: right">9.49 M</td>
    <td style="white-space: nowrap; text-align: right">105.39 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2597.70%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">250 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">9.18 M</td>
    <td style="white-space: nowrap; text-align: right">108.89 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5322.45%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">208 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">7.77 M</td>
    <td style="white-space: nowrap; text-align: right">128.62 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2597.31%</td>
    <td style="white-space: nowrap; text-align: right">84 ns</td>
    <td style="white-space: nowrap; text-align: right">250 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.0190 M</td>
    <td style="white-space: nowrap; text-align: right">52705.74 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.83%</td>
    <td style="white-space: nowrap; text-align: right">51583 ns</td>
    <td style="white-space: nowrap; text-align: right">65000 ns</td>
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
    <td style="white-space: nowrap;text-align: right">9.49 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">9.18 M</td>
    <td style="white-space: nowrap; text-align: right">1.03x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">7.77 M</td>
    <td style="white-space: nowrap; text-align: right">1.22x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.0190 M</td>
    <td style="white-space: nowrap; text-align: right">500.12x</td>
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
    <td style="white-space: nowrap; text-align: right">10.78 M</td>
    <td style="white-space: nowrap; text-align: right">92.80 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6971.18%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap; text-align: right">10.25 M</td>
    <td style="white-space: nowrap; text-align: right">97.58 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5608.88%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">208 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">2.56 M</td>
    <td style="white-space: nowrap; text-align: right">391.10 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2061.55%</td>
    <td style="white-space: nowrap; text-align: right">333 ns</td>
    <td style="white-space: nowrap; text-align: right">1083 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00442 M</td>
    <td style="white-space: nowrap; text-align: right">226462.99 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5.65%</td>
    <td style="white-space: nowrap; text-align: right">226625 ns</td>
    <td style="white-space: nowrap; text-align: right">260819.25 ns</td>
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
    <td style="white-space: nowrap;text-align: right">10.78 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap; text-align: right">10.25 M</td>
    <td style="white-space: nowrap; text-align: right">1.05x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">2.56 M</td>
    <td style="white-space: nowrap; text-align: right">4.21x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00442 M</td>
    <td style="white-space: nowrap; text-align: right">2440.22x</td>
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
    <td style="white-space: nowrap">dispatch_thing readallproperties</td>
    <td style="white-space: nowrap; text-align: right">15.14 M</td>
    <td style="white-space: nowrap; text-align: right">66.07 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1795.75%</td>
    <td style="white-space: nowrap; text-align: right">58.40 ns</td>
    <td style="white-space: nowrap; text-align: right">75 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">7.42 M</td>
    <td style="white-space: nowrap; text-align: right">134.70 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3218.61%</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
    <td style="white-space: nowrap; text-align: right">209 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap; text-align: right">6.02 M</td>
    <td style="white-space: nowrap; text-align: right">166.19 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1730.57%</td>
    <td style="white-space: nowrap; text-align: right">84 ns</td>
    <td style="white-space: nowrap; text-align: right">375 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00057 M</td>
    <td style="white-space: nowrap; text-align: right">1750745.07 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.35%</td>
    <td style="white-space: nowrap; text-align: right">1744000 ns</td>
    <td style="white-space: nowrap; text-align: right">1889883.00 ns</td>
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
    <td style="white-space: nowrap;text-align: right">15.14 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap; text-align: right">7.42 M</td>
    <td style="white-space: nowrap; text-align: right">2.04x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap; text-align: right">6.02 M</td>
    <td style="white-space: nowrap; text-align: right">2.52x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap; text-align: right">0.00057 M</td>
    <td style="white-space: nowrap; text-align: right">26499.73x</td>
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
    <td style="white-space: nowrap">dispatch readproperty</td>
    <td style="white-space: nowrap">104 B</td>
    <td>1.44x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">dispatch invokeaction</td>
    <td style="white-space: nowrap">128 B</td>
    <td>1.78x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">new (validates the Thing Description and handlers)</td>
    <td style="white-space: nowrap">4966981.07 B</td>
    <td>68985.85x</td>
  </tr>
</table>