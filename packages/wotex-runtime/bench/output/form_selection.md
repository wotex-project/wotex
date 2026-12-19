# Form and binding-profile selection

`Wotex.Runtime.FormSelector.select/5` and `select_thing/3` against two
binding profiles (MQTT, then HTTP and HTTPS). Each Interaction Affordance and
the top-level `forms` array hold one, 16 or 128 Forms, the last of which is
the only compatible one: a relative `https` href resolved against the
Thing Description `base`. Every earlier Form uses a `coap` URI that neither
profile declares, so each input is the worst-case scan at that size; 128 is
the Runtime Form scan limit.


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



__Input: 1 Form__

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
    <td style="white-space: nowrap">select Action Form (invokeaction)</td>
    <td style="white-space: nowrap; text-align: right">24.68 K</td>
    <td style="white-space: nowrap; text-align: right">40.53 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.99%</td>
    <td style="white-space: nowrap; text-align: right">39.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">50.96 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">23.53 K</td>
    <td style="white-space: nowrap; text-align: right">42.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.97%</td>
    <td style="white-space: nowrap; text-align: right">41.71 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">54.79 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">18.36 K</td>
    <td style="white-space: nowrap; text-align: right">54.48 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.05%</td>
    <td style="white-space: nowrap; text-align: right">54.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">68.96 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">select Action Form (invokeaction)</td>
    <td style="white-space: nowrap;text-align: right">24.68 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">23.53 K</td>
    <td style="white-space: nowrap; text-align: right">1.05x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">18.36 K</td>
    <td style="white-space: nowrap; text-align: right">1.34x</td>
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
    <td style="white-space: nowrap">select Action Form (invokeaction)</td>
    <td style="white-space: nowrap">66.55 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap">69.88 KB</td>
    <td>1.05x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap">91.75 KB</td>
    <td>1.38x</td>
  </tr>
</table>



__Input: 128 Forms__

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
    <td style="white-space: nowrap">select Action Form (invokeaction)</td>
    <td style="white-space: nowrap; text-align: right">249.28</td>
    <td style="white-space: nowrap; text-align: right">4.01 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.24%</td>
    <td style="white-space: nowrap; text-align: right">4.02 ms</td>
    <td style="white-space: nowrap; text-align: right">4.23 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">224.34</td>
    <td style="white-space: nowrap; text-align: right">4.46 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.31%</td>
    <td style="white-space: nowrap; text-align: right">4.46 ms</td>
    <td style="white-space: nowrap; text-align: right">4.88 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">175.15</td>
    <td style="white-space: nowrap; text-align: right">5.71 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1.81%</td>
    <td style="white-space: nowrap; text-align: right">5.70 ms</td>
    <td style="white-space: nowrap; text-align: right">5.98 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">select Action Form (invokeaction)</td>
    <td style="white-space: nowrap;text-align: right">249.28</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">224.34</td>
    <td style="white-space: nowrap; text-align: right">1.11x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">175.15</td>
    <td style="white-space: nowrap; text-align: right">1.42x</td>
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
    <td style="white-space: nowrap">select Action Form (invokeaction)</td>
    <td style="white-space: nowrap">6.89 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap">7.35 MB</td>
    <td>1.07x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap">10.09 MB</td>
    <td>1.46x</td>
  </tr>
</table>



__Input: 16 Forms__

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
    <td style="white-space: nowrap">select Action Form (invokeaction)</td>
    <td style="white-space: nowrap; text-align: right">1.92 K</td>
    <td style="white-space: nowrap; text-align: right">519.72 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.93%</td>
    <td style="white-space: nowrap; text-align: right">519.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">571.51 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">1.80 K</td>
    <td style="white-space: nowrap; text-align: right">555.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.59%</td>
    <td style="white-space: nowrap; text-align: right">556.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">610.66 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">1.31 K</td>
    <td style="white-space: nowrap; text-align: right">763.18 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.52%</td>
    <td style="white-space: nowrap; text-align: right">764.94 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">833.49 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">select Action Form (invokeaction)</td>
    <td style="white-space: nowrap;text-align: right">1.92 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">1.80 K</td>
    <td style="white-space: nowrap; text-align: right">1.07x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">1.31 K</td>
    <td style="white-space: nowrap; text-align: right">1.47x</td>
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
    <td style="white-space: nowrap">select Action Form (invokeaction)</td>
    <td style="white-space: nowrap">890.16 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap">948.88 KB</td>
    <td>1.07x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap">1300.33 KB</td>
    <td>1.46x</td>
  </tr>
</table>