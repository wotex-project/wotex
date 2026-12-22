# Observation admission and window resampling

One Property observation per feature and 1,000 ms step, with a deterministic
jitter below half a step, for 4, 16 and 64 features over 32, 128 and 512
steps (128, 2,048 and 32,768 observations). `Wotex.Nx.Observation.new/1`
admits every reading; `Wotex.Nx.Window.resample/4` selects schema-ordered
rows on the step grid with the `:latest` and `:nearest` strategies and a
maximum age of one step, with `:max_observations` raised to the input size.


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



__Input: 16 features x 128 rows__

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
    <td style="white-space: nowrap">Observation.new (every reading)</td>
    <td style="white-space: nowrap; text-align: right">1844.24</td>
    <td style="white-space: nowrap; text-align: right">0.54 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.45%</td>
    <td style="white-space: nowrap; text-align: right">0.53 ms</td>
    <td style="white-space: nowrap; text-align: right">0.83 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap; text-align: right">771.46</td>
    <td style="white-space: nowrap; text-align: right">1.30 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.04%</td>
    <td style="white-space: nowrap; text-align: right">1.29 ms</td>
    <td style="white-space: nowrap; text-align: right">1.36 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap; text-align: right">745.35</td>
    <td style="white-space: nowrap; text-align: right">1.34 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.66%</td>
    <td style="white-space: nowrap; text-align: right">1.34 ms</td>
    <td style="white-space: nowrap; text-align: right">1.42 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">Observation.new (every reading)</td>
    <td style="white-space: nowrap;text-align: right">1844.24</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap; text-align: right">771.46</td>
    <td style="white-space: nowrap; text-align: right">2.39x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap; text-align: right">745.35</td>
    <td style="white-space: nowrap; text-align: right">2.47x</td>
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
    <td style="white-space: nowrap">Observation.new (every reading)</td>
    <td style="white-space: nowrap">1.14 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap">1.41 MB</td>
    <td>1.23x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap">1.85 MB</td>
    <td>1.62x</td>
  </tr>
</table>



__Input: 4 features x 32 rows__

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
    <td style="white-space: nowrap">Observation.new (every reading)</td>
    <td style="white-space: nowrap; text-align: right">33.27 K</td>
    <td style="white-space: nowrap; text-align: right">30.05 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.66%</td>
    <td style="white-space: nowrap; text-align: right">29.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">34.25 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap; text-align: right">12.80 K</td>
    <td style="white-space: nowrap; text-align: right">78.10 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.32%</td>
    <td style="white-space: nowrap; text-align: right">77.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">87.58 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap; text-align: right">12.21 K</td>
    <td style="white-space: nowrap; text-align: right">81.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.31%</td>
    <td style="white-space: nowrap; text-align: right">81.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">95.06 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">Observation.new (every reading)</td>
    <td style="white-space: nowrap;text-align: right">33.27 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap; text-align: right">12.80 K</td>
    <td style="white-space: nowrap; text-align: right">2.6x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap; text-align: right">12.21 K</td>
    <td style="white-space: nowrap; text-align: right">2.72x</td>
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
    <td style="white-space: nowrap">Observation.new (every reading)</td>
    <td style="white-space: nowrap">73 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap">115.93 KB</td>
    <td>1.59x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap">143.62 KB</td>
    <td>1.97x</td>
  </tr>
</table>



__Input: 64 features x 512 rows__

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
    <td style="white-space: nowrap">Observation.new (every reading)</td>
    <td style="white-space: nowrap; text-align: right">112.82</td>
    <td style="white-space: nowrap; text-align: right">8.86 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.15%</td>
    <td style="white-space: nowrap; text-align: right">8.68 ms</td>
    <td style="white-space: nowrap; text-align: right">12.66 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap; text-align: right">47.24</td>
    <td style="white-space: nowrap; text-align: right">21.17 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.63%</td>
    <td style="white-space: nowrap; text-align: right">20.87 ms</td>
    <td style="white-space: nowrap; text-align: right">28.00 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap; text-align: right">42.89</td>
    <td style="white-space: nowrap; text-align: right">23.31 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.33%</td>
    <td style="white-space: nowrap; text-align: right">23.08 ms</td>
    <td style="white-space: nowrap; text-align: right">32.41 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">Observation.new (every reading)</td>
    <td style="white-space: nowrap;text-align: right">112.82</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap; text-align: right">47.24</td>
    <td style="white-space: nowrap; text-align: right">2.39x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap; text-align: right">42.89</td>
    <td style="white-space: nowrap; text-align: right">2.63x</td>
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
    <td style="white-space: nowrap">Observation.new (every reading)</td>
    <td style="white-space: nowrap">18.25 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap">22.82 MB</td>
    <td>1.25x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap">29.82 MB</td>
    <td>1.63x</td>
  </tr>
</table>