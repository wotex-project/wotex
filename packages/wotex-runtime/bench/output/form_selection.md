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
    <td style="white-space: nowrap; text-align: right">48.87 K</td>
    <td style="white-space: nowrap; text-align: right">20.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;25.01%</td>
    <td style="white-space: nowrap; text-align: right">18.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">40.25 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">46.22 K</td>
    <td style="white-space: nowrap; text-align: right">21.64 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;36.53%</td>
    <td style="white-space: nowrap; text-align: right">20 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">45.13 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">37.78 K</td>
    <td style="white-space: nowrap; text-align: right">26.47 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;20.64%</td>
    <td style="white-space: nowrap; text-align: right">25.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">39.92 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">48.87 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">46.22 K</td>
    <td style="white-space: nowrap; text-align: right">1.06x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">37.78 K</td>
    <td style="white-space: nowrap; text-align: right">1.29x</td>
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
    <td style="white-space: nowrap">32.86 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap">34.42 KB</td>
    <td>1.05x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap">43.52 KB</td>
    <td>1.32x</td>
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
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">4.05 K</td>
    <td style="white-space: nowrap; text-align: right">246.77 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.11%</td>
    <td style="white-space: nowrap; text-align: right">240.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">298.48 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Action Form (invokeaction)</td>
    <td style="white-space: nowrap; text-align: right">4.05 K</td>
    <td style="white-space: nowrap; text-align: right">246.98 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;18.04%</td>
    <td style="white-space: nowrap; text-align: right">240.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">357.38 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">3.97 K</td>
    <td style="white-space: nowrap; text-align: right">252.16 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;15.48%</td>
    <td style="white-space: nowrap; text-align: right">241.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">331.68 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap;text-align: right">4.05 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Action Form (invokeaction)</td>
    <td style="white-space: nowrap; text-align: right">4.05 K</td>
    <td style="white-space: nowrap; text-align: right">1.0x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">3.97 K</td>
    <td style="white-space: nowrap; text-align: right">1.02x</td>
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
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap">358.58 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">select Action Form (invokeaction)</td>
    <td style="white-space: nowrap">350.27 KB</td>
    <td>0.98x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap">350.96 KB</td>
    <td>0.98x</td>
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
    <td style="white-space: nowrap; text-align: right">21.87 K</td>
    <td style="white-space: nowrap; text-align: right">45.73 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.94%</td>
    <td style="white-space: nowrap; text-align: right">45.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">54.64 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">19.73 K</td>
    <td style="white-space: nowrap; text-align: right">50.69 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.70%</td>
    <td style="white-space: nowrap; text-align: right">50.04 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">65.50 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">17.16 K</td>
    <td style="white-space: nowrap; text-align: right">58.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.90%</td>
    <td style="white-space: nowrap; text-align: right">57.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">79.21 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">21.87 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap; text-align: right">19.73 K</td>
    <td style="white-space: nowrap; text-align: right">1.11x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap; text-align: right">17.16 K</td>
    <td style="white-space: nowrap; text-align: right">1.27x</td>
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
    <td style="white-space: nowrap">69.91 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">select Property Form (readproperty)</td>
    <td style="white-space: nowrap">71.63 KB</td>
    <td>1.02x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">select top-level Form (readallproperties)</td>
    <td style="white-space: nowrap">80.73 KB</td>
    <td>1.15x</td>
  </tr>
</table>