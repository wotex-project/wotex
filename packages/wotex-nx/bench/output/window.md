# Observation admission and window resampling

One Property observation per feature and 1,000 ms step, with a deterministic
jitter below half a step, for 4, 16 and 64 features over 32, 128 and 512
steps (128, 2,048 and 32,768 observations). A fourth input groups the
2,048 readings into eight reports per feature every eight steps.
`Wotex.Nx.Observation.new/1` admits every reading.
`Wotex.Nx.Window.resample/4` selects schema-ordered rows using `:exact`,
`:latest` and `:nearest` with a maximum age of one step and
`:max_observations` raised to the input size.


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
    <td style="white-space: nowrap">3</td>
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
    <td style="white-space: nowrap; text-align: right">1.77 K</td>
    <td style="white-space: nowrap; text-align: right">0.57 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.77%</td>
    <td style="white-space: nowrap; text-align: right">0.55 ms</td>
    <td style="white-space: nowrap; text-align: right">0.77 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap; text-align: right">1.02 K</td>
    <td style="white-space: nowrap; text-align: right">0.99 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;16.87%</td>
    <td style="white-space: nowrap; text-align: right">0.93 ms</td>
    <td style="white-space: nowrap; text-align: right">1.55 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap; text-align: right">0.69 K</td>
    <td style="white-space: nowrap; text-align: right">1.45 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;18.48%</td>
    <td style="white-space: nowrap; text-align: right">1.41 ms</td>
    <td style="white-space: nowrap; text-align: right">2.20 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap; text-align: right">0.66 K</td>
    <td style="white-space: nowrap; text-align: right">1.51 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;20.98%</td>
    <td style="white-space: nowrap; text-align: right">1.45 ms</td>
    <td style="white-space: nowrap; text-align: right">2.72 ms</td>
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
    <td style="white-space: nowrap;text-align: right">1.77 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap; text-align: right">1.02 K</td>
    <td style="white-space: nowrap; text-align: right">1.74x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap; text-align: right">0.69 K</td>
    <td style="white-space: nowrap; text-align: right">2.57x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap; text-align: right">0.66 K</td>
    <td style="white-space: nowrap; text-align: right">2.67x</td>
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
    <td style="white-space: nowrap">0.92 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap">1.20 MB</td>
    <td>1.3x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap">1.24 MB</td>
    <td>1.35x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap">1.24 MB</td>
    <td>1.35x</td>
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
    <td style="white-space: nowrap">Observation.new (every reading)</td>
    <td style="white-space: nowrap">364.97 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap">165.09 K</td>
    <td>0.45x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap">207.68 K</td>
    <td>0.57x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap">207.79 K</td>
    <td>0.57x</td>
  </tr>
</table>


__Input: 16 features x 128 rows, bursts of 8__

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
    <td style="white-space: nowrap; text-align: right">1769.90</td>
    <td style="white-space: nowrap; text-align: right">0.57 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.97%</td>
    <td style="white-space: nowrap; text-align: right">0.55 ms</td>
    <td style="white-space: nowrap; text-align: right">0.78 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap; text-align: right">763.96</td>
    <td style="white-space: nowrap; text-align: right">1.31 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;24.82%</td>
    <td style="white-space: nowrap; text-align: right">1.27 ms</td>
    <td style="white-space: nowrap; text-align: right">2.43 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap; text-align: right">756.55</td>
    <td style="white-space: nowrap; text-align: right">1.32 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;23.29%</td>
    <td style="white-space: nowrap; text-align: right">1.30 ms</td>
    <td style="white-space: nowrap; text-align: right">2.13 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap; text-align: right">709.36</td>
    <td style="white-space: nowrap; text-align: right">1.41 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;22.99%</td>
    <td style="white-space: nowrap; text-align: right">1.36 ms</td>
    <td style="white-space: nowrap; text-align: right">2.55 ms</td>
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
    <td style="white-space: nowrap;text-align: right">1769.90</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap; text-align: right">763.96</td>
    <td style="white-space: nowrap; text-align: right">2.32x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap; text-align: right">756.55</td>
    <td style="white-space: nowrap; text-align: right">2.34x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap; text-align: right">709.36</td>
    <td style="white-space: nowrap; text-align: right">2.5x</td>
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
    <td style="white-space: nowrap">0.92 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap">1.11 MB</td>
    <td>1.21x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap">1.13 MB</td>
    <td>1.22x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap">1.12 MB</td>
    <td>1.22x</td>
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
    <td style="white-space: nowrap">Observation.new (every reading)</td>
    <td style="white-space: nowrap">365.02 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap">166.18 K</td>
    <td>0.46x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap">174.84 K</td>
    <td>0.48x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap">171.14 K</td>
    <td>0.47x</td>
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
    <td style="white-space: nowrap; text-align: right">29.50 K</td>
    <td style="white-space: nowrap; text-align: right">33.89 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;20.35%</td>
    <td style="white-space: nowrap; text-align: right">32.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">62.67 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap; text-align: right">11.57 K</td>
    <td style="white-space: nowrap; text-align: right">86.43 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;164.25%</td>
    <td style="white-space: nowrap; text-align: right">62.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">451.68 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap; text-align: right">11.09 K</td>
    <td style="white-space: nowrap; text-align: right">90.16 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;47.69%</td>
    <td style="white-space: nowrap; text-align: right">74.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">250.38 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap; text-align: right">10.81 K</td>
    <td style="white-space: nowrap; text-align: right">92.53 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;50.85%</td>
    <td style="white-space: nowrap; text-align: right">74.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">265.50 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">29.50 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap; text-align: right">11.57 K</td>
    <td style="white-space: nowrap; text-align: right">2.55x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap; text-align: right">11.09 K</td>
    <td style="white-space: nowrap; text-align: right">2.66x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap; text-align: right">10.81 K</td>
    <td style="white-space: nowrap; text-align: right">2.73x</td>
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
    <td style="white-space: nowrap">58.72 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap">99.12 KB</td>
    <td>1.69x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap">102.12 KB</td>
    <td>1.74x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap">102.12 KB</td>
    <td>1.74x</td>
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
    <td style="white-space: nowrap">Observation.new (every reading)</td>
    <td style="white-space: nowrap">23.21 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap">15.80 K</td>
    <td>0.68x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap">18.55 K</td>
    <td>0.8x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap">18.55 K</td>
    <td>0.8x</td>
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
    <td style="white-space: nowrap; text-align: right">70.44</td>
    <td style="white-space: nowrap; text-align: right">14.20 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;34.28%</td>
    <td style="white-space: nowrap; text-align: right">11.48 ms</td>
    <td style="white-space: nowrap; text-align: right">26.76 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap; text-align: right">32.45</td>
    <td style="white-space: nowrap; text-align: right">30.81 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.34%</td>
    <td style="white-space: nowrap; text-align: right">30.81 ms</td>
    <td style="white-space: nowrap; text-align: right">40.01 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap; text-align: right">30.41</td>
    <td style="white-space: nowrap; text-align: right">32.89 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;19.84%</td>
    <td style="white-space: nowrap; text-align: right">30.68 ms</td>
    <td style="white-space: nowrap; text-align: right">57.52 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap; text-align: right">28.25</td>
    <td style="white-space: nowrap; text-align: right">35.40 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.05%</td>
    <td style="white-space: nowrap; text-align: right">34.69 ms</td>
    <td style="white-space: nowrap; text-align: right">48.08 ms</td>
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
    <td style="white-space: nowrap;text-align: right">70.44</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap; text-align: right">32.45</td>
    <td style="white-space: nowrap; text-align: right">2.17x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap; text-align: right">30.41</td>
    <td style="white-space: nowrap; text-align: right">2.32x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap; text-align: right">28.25</td>
    <td style="white-space: nowrap; text-align: right">2.49x</td>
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
    <td style="white-space: nowrap">14.75 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap">20.29 MB</td>
    <td>1.38x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap">19.54 MB</td>
    <td>1.32x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap">20.29 MB</td>
    <td>1.38x</td>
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
    <td style="white-space: nowrap">Observation.new (every reading)</td>
    <td style="white-space: nowrap">5.84 M</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :nearest</td>
    <td style="white-space: nowrap">3.31 M</td>
    <td>0.57x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :exact</td>
    <td style="white-space: nowrap">2.67 M</td>
    <td>0.46x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resample :latest</td>
    <td style="white-space: nowrap">3.32 M</td>
    <td>0.57x</td>
  </tr>
</table>