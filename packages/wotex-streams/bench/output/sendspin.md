# Local Sendspin player receipt

Each cycle validates a supervised session, opens it, starts local receipt, offers one 4,813-byte player body and retires the attachment. Successful delivery releases the 4,800 sample bytes. Withdrawal refuses the offer before projection. The peer observations and clocks are fixed. Memory covers the measuring process. No network, pairing or playback time is included.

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
    <td style="white-space: nowrap">validate attachment</td>
    <td style="white-space: nowrap; text-align: right">9.38 K</td>
    <td style="white-space: nowrap; text-align: right">106.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.14%</td>
    <td style="white-space: nowrap; text-align: right">105.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">134.01 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">retire on withdrawal</td>
    <td style="white-space: nowrap; text-align: right">1.82 K</td>
    <td style="white-space: nowrap; text-align: right">548.26 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.13%</td>
    <td style="white-space: nowrap; text-align: right">546.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">605.09 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">one chunk and close</td>
    <td style="white-space: nowrap; text-align: right">1.66 K</td>
    <td style="white-space: nowrap; text-align: right">602.09 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.48%</td>
    <td style="white-space: nowrap; text-align: right">600 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">662.31 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">validate attachment</td>
    <td style="white-space: nowrap;text-align: right">9.38 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">retire on withdrawal</td>
    <td style="white-space: nowrap; text-align: right">1.82 K</td>
    <td style="white-space: nowrap; text-align: right">5.14x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">one chunk and close</td>
    <td style="white-space: nowrap; text-align: right">1.66 K</td>
    <td style="white-space: nowrap; text-align: right">5.65x</td>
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
    <td style="white-space: nowrap">validate attachment</td>
    <td style="white-space: nowrap">111.38 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">retire on withdrawal</td>
    <td style="white-space: nowrap">136.98 KB</td>
    <td>1.23x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">one chunk and close</td>
    <td style="white-space: nowrap">146.90 KB</td>
    <td>1.32x</td>
  </tr>
</table>