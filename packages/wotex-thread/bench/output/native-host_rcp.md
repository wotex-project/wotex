# Thread host against the simulated RCP

The public `Wotex.Thread` API end to end: the BEAM client, the Port, the first-party OpenThread host of the native build and the pinned OpenThread simulation RCP over Spinel, on a network the host formed as leader with its commissioner active. The jobs inspect the State, export and validate the Active Dataset, open a State subscription, receive its initial report and close it, send a `MGMT_ACTIVE_SET` with a newer Active Timestamp to the leader, and add and remove one joiner admission.

## System

Benchmark suite executing on the following system:

<table style="width: 1%">
  <tr>
    <th style="width: 1%; white-space: nowrap">Operating System</th>
    <td>Linux</td>
  </tr><tr>
    <th style="white-space: nowrap">CPU Information</th>
    <td style="white-space: nowrap">Unrecognized processor</td>
  </tr><tr>
    <th style="white-space: nowrap">Number of Available Cores</th>
    <td style="white-space: nowrap">4</td>
  </tr><tr>
    <th style="white-space: nowrap">Available Memory</th>
    <td style="white-space: nowrap">15.72 GB</td>
  </tr><tr>
    <th style="white-space: nowrap">Elixir Version</th>
    <td style="white-space: nowrap">1.18.4</td>
  </tr><tr>
    <th style="white-space: nowrap">Erlang Version</th>
    <td style="white-space: nowrap">27.3.4.18</td>
  </tr>
</table>

## Configuration

Benchmark suite executing with the following configuration:

<table style="width: 1%">
  <tr>
    <th style="width: 1%">:time</th>
    <td style="white-space: nowrap">10 s</td>
  </tr><tr>
    <th>:parallel</th>
    <td style="white-space: nowrap">1</td>
  </tr><tr>
    <th>:warmup</th>
    <td style="white-space: nowrap">2 s</td>
  </tr>
</table>

## Statistics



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
    <td style="white-space: nowrap">get_dataset active</td>
    <td style="white-space: nowrap; text-align: right">11.93 K</td>
    <td style="white-space: nowrap; text-align: right">83.85 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;109.46%</td>
    <td style="white-space: nowrap; text-align: right">69.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">341.73 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">inspect_state</td>
    <td style="white-space: nowrap; text-align: right">10.45 K</td>
    <td style="white-space: nowrap; text-align: right">95.69 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;78.05%</td>
    <td style="white-space: nowrap; text-align: right">93.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">208.24 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate_dataset active</td>
    <td style="white-space: nowrap; text-align: right">7.49 K</td>
    <td style="white-space: nowrap; text-align: right">133.59 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;158.69%</td>
    <td style="white-space: nowrap; text-align: right">81.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1053.28 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">add_joiner and remove_joiner</td>
    <td style="white-space: nowrap; text-align: right">5.64 K</td>
    <td style="white-space: nowrap; text-align: right">177.30 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;125.05%</td>
    <td style="white-space: nowrap; text-align: right">143.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">885.62 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">subscribe State, initial report, unsubscribe</td>
    <td style="white-space: nowrap; text-align: right">3.12 K</td>
    <td style="white-space: nowrap; text-align: right">321.01 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;155.10%</td>
    <td style="white-space: nowrap; text-align: right">255.34 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1983.92 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">management_active_set newer timestamp</td>
    <td style="white-space: nowrap; text-align: right">0.60 K</td>
    <td style="white-space: nowrap; text-align: right">1675.07 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;147.42%</td>
    <td style="white-space: nowrap; text-align: right">1410.36 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">5459.23 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">get_dataset active</td>
    <td style="white-space: nowrap;text-align: right">11.93 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">inspect_state</td>
    <td style="white-space: nowrap; text-align: right">10.45 K</td>
    <td style="white-space: nowrap; text-align: right">1.14x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate_dataset active</td>
    <td style="white-space: nowrap; text-align: right">7.49 K</td>
    <td style="white-space: nowrap; text-align: right">1.59x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">add_joiner and remove_joiner</td>
    <td style="white-space: nowrap; text-align: right">5.64 K</td>
    <td style="white-space: nowrap; text-align: right">2.11x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">subscribe State, initial report, unsubscribe</td>
    <td style="white-space: nowrap; text-align: right">3.12 K</td>
    <td style="white-space: nowrap; text-align: right">3.83x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">management_active_set newer timestamp</td>
    <td style="white-space: nowrap; text-align: right">0.60 K</td>
    <td style="white-space: nowrap; text-align: right">19.98x</td>
  </tr>

</table>