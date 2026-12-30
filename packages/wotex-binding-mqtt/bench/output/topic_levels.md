# Topic Filter matching near the byte limit

Each call validates a Topic Filter and a Topic Name and checks the match
result. The inputs separate long literal spans from repeated empty levels
and single-level wildcards. The alternating filter is 65,533 bytes long.
The single wildcard stands for one 65,533-byte level. The remaining
filters reach the 65,535-byte limit.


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
    <td style="white-space: nowrap">2</td>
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



__Input: all separators__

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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap; text-align: right">3.66 K</td>
    <td style="white-space: nowrap; text-align: right">272.89 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;14.59%</td>
    <td style="white-space: nowrap; text-align: right">266.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">393.80 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap;text-align: right">3.66 K</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">480 B</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">136.02 K</td>
    <td>&nbsp;</td>
  </tr>
</table>


__Input: parent of a final #__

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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap; text-align: right">3.02 K</td>
    <td style="white-space: nowrap; text-align: right">330.68 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;29.57%</td>
    <td style="white-space: nowrap; text-align: right">304.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">731.90 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap;text-align: right">3.02 K</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">560 B</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">187.98 K</td>
    <td>&nbsp;</td>
  </tr>
</table>


__Input: literal after a wildcard__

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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap; text-align: right">3.19 K</td>
    <td style="white-space: nowrap; text-align: right">313.85 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;15.12%</td>
    <td style="white-space: nowrap; text-align: right">303.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">499.64 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap;text-align: right">3.19 K</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">536 B</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">187.98 K</td>
    <td>&nbsp;</td>
  </tr>
</table>


__Input: one long level__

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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap; text-align: right">7.54 K</td>
    <td style="white-space: nowrap; text-align: right">132.64 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;59.76%</td>
    <td style="white-space: nowrap; text-align: right">124 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">212.24 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap;text-align: right">7.54 K</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">472 B</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">68.88 K</td>
    <td>&nbsp;</td>
  </tr>
</table>


__Input: last byte differs__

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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap; text-align: right">3.16 K</td>
    <td style="white-space: nowrap; text-align: right">316.59 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.32%</td>
    <td style="white-space: nowrap; text-align: right">307.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">480.10 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap;text-align: right">3.16 K</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">536 B</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">187.98 K</td>
    <td>&nbsp;</td>
  </tr>
</table>


__Input: single-level wildcards__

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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap; text-align: right">963.12</td>
    <td style="white-space: nowrap; text-align: right">1.04 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.83%</td>
    <td style="white-space: nowrap; text-align: right">1.01 ms</td>
    <td style="white-space: nowrap; text-align: right">1.44 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap;text-align: right">963.12</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">392 B</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">396.12 K</td>
    <td>&nbsp;</td>
  </tr>
</table>


__Input: alternating literals and wildcards__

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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap; text-align: right">323.50</td>
    <td style="white-space: nowrap; text-align: right">3.09 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.58%</td>
    <td style="white-space: nowrap; text-align: right">3.00 ms</td>
    <td style="white-space: nowrap; text-align: right">4.52 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap;text-align: right">323.50</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">1.63 MB</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">545.09 K</td>
    <td>&nbsp;</td>
  </tr>
</table>


__Input: misplaced #__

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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap; text-align: right">7.53 K</td>
    <td style="white-space: nowrap; text-align: right">132.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;35.25%</td>
    <td style="white-space: nowrap; text-align: right">121.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">263.57 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap;text-align: right">7.53 K</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">272 B</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">Topic.matches?/2</td>
    <td style="white-space: nowrap">67.20 K</td>
    <td>&nbsp;</td>
  </tr>
</table>