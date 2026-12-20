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
    <td style="white-space: nowrap; text-align: right">23.03 K</td>
    <td style="white-space: nowrap; text-align: right">43.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.05%</td>
    <td style="white-space: nowrap; text-align: right">42.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">58.71 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">22.22 K</td>
    <td style="white-space: nowrap; text-align: right">45.01 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;14.42%</td>
    <td style="white-space: nowrap; text-align: right">43.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">61 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">17.46 K</td>
    <td style="white-space: nowrap; text-align: right">57.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;16.36%</td>
    <td style="white-space: nowrap; text-align: right">54.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">91.22 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">23.03 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">22.22 K</td>
    <td style="white-space: nowrap; text-align: right">1.04x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">17.46 K</td>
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
    <td style="white-space: nowrap; text-align: right">238.38</td>
    <td style="white-space: nowrap; text-align: right">4.20 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.21%</td>
    <td style="white-space: nowrap; text-align: right">4.15 ms</td>
    <td style="white-space: nowrap; text-align: right">4.95 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">231.06</td>
    <td style="white-space: nowrap; text-align: right">4.33 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.75%</td>
    <td style="white-space: nowrap; text-align: right">4.30 ms</td>
    <td style="white-space: nowrap; text-align: right">4.69 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">167.69</td>
    <td style="white-space: nowrap; text-align: right">5.96 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.45%</td>
    <td style="white-space: nowrap; text-align: right">5.90 ms</td>
    <td style="white-space: nowrap; text-align: right">7.13 ms</td>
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
    <td style="white-space: nowrap;text-align: right">238.38</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">231.06</td>
    <td style="white-space: nowrap; text-align: right">1.03x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">167.69</td>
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
    <td style="white-space: nowrap; text-align: right">1.85 K</td>
    <td style="white-space: nowrap; text-align: right">539.89 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.49%</td>
    <td style="white-space: nowrap; text-align: right">536.17 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">636.88 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">1.78 K</td>
    <td style="white-space: nowrap; text-align: right">561.45 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.25%</td>
    <td style="white-space: nowrap; text-align: right">560.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">601.65 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">1.33 K</td>
    <td style="white-space: nowrap; text-align: right">750.22 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.15%</td>
    <td style="white-space: nowrap; text-align: right">747.94 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">803.79 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">1.85 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">1.78 K</td>
    <td style="white-space: nowrap; text-align: right">1.04x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">1.33 K</td>
    <td style="white-space: nowrap; text-align: right">1.39x</td>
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