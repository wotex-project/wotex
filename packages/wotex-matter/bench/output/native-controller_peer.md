# Matter controller against the all-clusters peer

The public `Wotex.Matter` API end to end against the pinned connectedhomeip all-clusters example, commissioned on the network by a persistent controller: the BEAM client, the Port, the first-party controller host and the SDK controller, and the peer. The jobs read OnOff, read the four Descriptor attributes of two endpoints in one batch, discover the endpoints, write the Thermostat OccupiedHeatingSetpoint, invoke the OnOff Toggle command, and invoke Toggle and wait for the resulting OnOff subscription report. The controller host and the peer are the x86_64 Linux builds of `mix wotex.software.build`, so the benchmark runs in the software lane's linux/amd64 hexpm/elixir container on a private Docker network; on an arm64 host that container's user space is translated (Rosetta under OrbStack), which slows the BEAM, the host and the peer alike. The controller host writes the SDK's log to its standard error, here a file, as it does in production; that cost is part of every measurement.

## System

Benchmark suite executing on the following system:

<table style="width: 1%">
  <tr>
    <th style="width: 1%; white-space: nowrap">Operating System</th>
    <td>Linux</td>
  </tr><tr>
    <th style="white-space: nowrap">CPU Information</th>
    <td style="white-space: nowrap">VirtualApple @ 2.50GHz</td>
  </tr><tr>
    <th style="white-space: nowrap">Number of Available Cores</th>
    <td style="white-space: nowrap">8</td>
  </tr><tr>
    <th style="white-space: nowrap">Available Memory</th>
    <td style="white-space: nowrap">17.53 GB</td>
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
    <td style="white-space: nowrap">read_attribute OnOff</td>
    <td style="white-space: nowrap; text-align: right">153.93</td>
    <td style="white-space: nowrap; text-align: right">6.50 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.48%</td>
    <td style="white-space: nowrap; text-align: right">6.27 ms</td>
    <td style="white-space: nowrap; text-align: right">9.03 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">write_attribute OccupiedHeatingSetpoint</td>
    <td style="white-space: nowrap; text-align: right">145.30</td>
    <td style="white-space: nowrap; text-align: right">6.88 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.45%</td>
    <td style="white-space: nowrap; text-align: right">6.67 ms</td>
    <td style="white-space: nowrap; text-align: right">9.91 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">invoke_command OnOff Toggle</td>
    <td style="white-space: nowrap; text-align: right">53.27</td>
    <td style="white-space: nowrap; text-align: right">18.77 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;52.05%</td>
    <td style="white-space: nowrap; text-align: right">20.72 ms</td>
    <td style="white-space: nowrap; text-align: right">29.88 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">Toggle until its OnOff subscription report</td>
    <td style="white-space: nowrap; text-align: right">35.33</td>
    <td style="white-space: nowrap; text-align: right">28.31 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;17.11%</td>
    <td style="white-space: nowrap; text-align: right">27.21 ms</td>
    <td style="white-space: nowrap; text-align: right">54.09 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_paths Descriptor of two endpoints (8 paths)</td>
    <td style="white-space: nowrap; text-align: right">29.94</td>
    <td style="white-space: nowrap; text-align: right">33.40 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.39%</td>
    <td style="white-space: nowrap; text-align: right">32.38 ms</td>
    <td style="white-space: nowrap; text-align: right">42.35 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">discover_endpoints</td>
    <td style="white-space: nowrap; text-align: right">13.16</td>
    <td style="white-space: nowrap; text-align: right">76.01 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.66%</td>
    <td style="white-space: nowrap; text-align: right">75.93 ms</td>
    <td style="white-space: nowrap; text-align: right">83.54 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">read_attribute OnOff</td>
    <td style="white-space: nowrap;text-align: right">153.93</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">write_attribute OccupiedHeatingSetpoint</td>
    <td style="white-space: nowrap; text-align: right">145.30</td>
    <td style="white-space: nowrap; text-align: right">1.06x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">invoke_command OnOff Toggle</td>
    <td style="white-space: nowrap; text-align: right">53.27</td>
    <td style="white-space: nowrap; text-align: right">2.89x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">Toggle until its OnOff subscription report</td>
    <td style="white-space: nowrap; text-align: right">35.33</td>
    <td style="white-space: nowrap; text-align: right">4.36x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_paths Descriptor of two endpoints (8 paths)</td>
    <td style="white-space: nowrap; text-align: right">29.94</td>
    <td style="white-space: nowrap; text-align: right">5.14x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">discover_endpoints</td>
    <td style="white-space: nowrap; text-align: right">13.16</td>
    <td style="white-space: nowrap; text-align: right">11.7x</td>
  </tr>

</table>