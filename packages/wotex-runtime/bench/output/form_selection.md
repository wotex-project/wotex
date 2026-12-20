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
    <td style="white-space: nowrap; text-align: right">25.57 K</td>
    <td style="white-space: nowrap; text-align: right">39.11 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.51%</td>
    <td style="white-space: nowrap; text-align: right">38.17 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">51.08 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">24.67 K</td>
    <td style="white-space: nowrap; text-align: right">40.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.10%</td>
    <td style="white-space: nowrap; text-align: right">39.71 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">51.92 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">19.07 K</td>
    <td style="white-space: nowrap; text-align: right">52.44 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.50%</td>
    <td style="white-space: nowrap; text-align: right">51.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">65.33 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">25.57 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">24.67 K</td>
    <td style="white-space: nowrap; text-align: right">1.04x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">19.07 K</td>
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
    <td style="white-space: nowrap; text-align: right">257.36</td>
    <td style="white-space: nowrap; text-align: right">3.89 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.92%</td>
    <td style="white-space: nowrap; text-align: right">3.88 ms</td>
    <td style="white-space: nowrap; text-align: right">4.26 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">246.18</td>
    <td style="white-space: nowrap; text-align: right">4.06 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.17%</td>
    <td style="white-space: nowrap; text-align: right">4.05 ms</td>
    <td style="white-space: nowrap; text-align: right">4.31 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">178.60</td>
    <td style="white-space: nowrap; text-align: right">5.60 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.50%</td>
    <td style="white-space: nowrap; text-align: right">5.58 ms</td>
    <td style="white-space: nowrap; text-align: right">6.11 ms</td>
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
    <td style="white-space: nowrap;text-align: right">257.36</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">246.18</td>
    <td style="white-space: nowrap; text-align: right">1.05x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">178.60</td>
    <td style="white-space: nowrap; text-align: right">1.44x</td>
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
    <td style="white-space: nowrap; text-align: right">1.98 K</td>
    <td style="white-space: nowrap; text-align: right">503.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.49%</td>
    <td style="white-space: nowrap; text-align: right">502.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">553.91 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">1.88 K</td>
    <td style="white-space: nowrap; text-align: right">530.99 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.24%</td>
    <td style="white-space: nowrap; text-align: right">526.94 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">590.15 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">1.38 K</td>
    <td style="white-space: nowrap; text-align: right">722.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.27%</td>
    <td style="white-space: nowrap; text-align: right">720.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">787.11 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">1.98 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">1.88 K</td>
    <td style="white-space: nowrap; text-align: right">1.05x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">1.38 K</td>
    <td style="white-space: nowrap; text-align: right">1.43x</td>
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