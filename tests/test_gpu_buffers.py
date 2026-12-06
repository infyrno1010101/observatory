"""NVML declarations can be reused while every query still returns fresh data."""
import unittest
from main import GPU


class FakeNVML:
    def __init__(self):self.count=3;self.util=0;self.name=b'GPU A';self.used=2**30;self.calls=[]
    def nvmlDeviceGetHandleByIndex_v2(self,index,handle):return 0
    def nvmlDeviceGetName(self,handle,buffer,size):buffer.value=self.name;return 0
    def nvmlDeviceGetUtilizationRates(self,handle,value):value._obj.gpu=self.util;return 0
    def nvmlDeviceGetMemoryInfo(self,handle,value):
        value._obj.total=4*2**30;value._obj.used=self.used;return 0
    def nvmlDeviceGetComputeRunningProcesses_v3(self,handle,count,entries):
        self.calls.append(None if entries is None else len(entries))
        if entries is None:count._obj.value=self.count;return 7 if self.count else 0
        assert count._obj.value==len(entries)
        if len(entries)<self.count:count._obj.value=self.count;return 7
        for i in range(self.count):entries[i].pid=100+i;entries[i].usedGpuMemory=(i+1)*2**20
        count._obj.value=self.count;return 0
    def nvmlDeviceGetGraphicsRunningProcesses_v3(self,handle,count,entries):count._obj.value=0;return 0


class GPUBufferTests(unittest.TestCase):
    def gpu(self):
        gpu=GPU.__new__(GPU);gpu.lib=FakeNVML();gpu.reason='test';gpu._process_array_types={};gpu._process_capacity={};return gpu
    def test_reused_declarations_do_not_cache_readings(self):
        gpu=self.gpu();first=gpu.sample();declarations=dict(gpu._process_array_types)
        gpu.lib.name=b'GPU B';gpu.lib.util=40;gpu.lib.used=3*2**30
        latest=gpu.sample()
        self.assertEqual(gpu._process_array_types,declarations)
        self.assertEqual((first['name'],first['util'],first['used']),('GPU A',0,1.))
        self.assertEqual((latest['name'],latest['util'],latest['used']),('GPU B',40,3.))
        self.assertEqual(latest['processMemory'][100],2**20)
        self.assertEqual(len(gpu.lib.calls),2)
        self.assertNotIn(None,gpu.lib.calls)
    def test_changing_process_counts_keep_declarations_bounded_and_complete(self):
        gpu=self.gpu()
        for count in range(1,81):
            gpu.lib.count=count;reading=gpu.sample()
            self.assertEqual(len(reading['processMemory']),count)
            self.assertLessEqual(len(gpu._process_array_types),64)
        gpu.lib.count=1
        self.assertEqual(gpu.sample()['processMemory'],{100:2**20})

    def test_population_growth_retries_then_shrink_and_zero_are_fresh(self):
        gpu=self.gpu();gpu.lib.count=35
        self.assertEqual(len(gpu.sample()['processMemory']),35)
        self.assertEqual(len(gpu.lib.calls),2)
        gpu.lib.calls.clear()
        self.assertEqual(len(gpu.sample()['processMemory']),35)
        self.assertEqual(len(gpu.lib.calls),1)
        gpu.lib.count=1;self.assertEqual(gpu.sample()['processMemory'],{100:2**20})
        gpu.lib.count=0;reading=gpu.sample()
        self.assertEqual(reading['processMemory'],{})
        self.assertIn('compute',reading['processSource'])

    def test_invalid_or_unavailable_queries_cannot_publish_stale_records(self):
        gpu=self.gpu();self.assertTrue(gpu.sample()['processMemory'])
        gpu.lib.count=65537;gpu.lib.calls.clear()
        self.assertEqual(gpu.sample()['processMemory'],{})
        self.assertEqual(len(gpu.lib.calls),1)
        gpu.lib.nvmlDeviceGetComputeRunningProcesses_v3=lambda *args:3
        self.assertEqual(gpu.sample()['processMemory'],{})


if __name__=='__main__':unittest.main()
