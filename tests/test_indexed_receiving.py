import random
import sys
import unittest
from decimal import Decimal
from pathlib import Path
from time import perf_counter
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
import receive_inventory as receiving

class IndexedReceivingTests(unittest.TestCase):
    def compare(self,lines,slots,balances,**kwargs):
        a=receiving.build_plan(lines,slots,balances,**kwargs)
        b=receiving.build_plan_indexed(lines,slots,balances,**kwargs)
        self.assertEqual(a,b)
        return b

    def test_existing_first_and_empty_priority_across_signatures(self):
        slots=[(1,"A",2,10,20,10,10,"0.002",1),
               (2,"B",4,10,40,10,10,"0.004",1),
               (3,"C",2,10,20,10,10,"0.002",1),
               (4,"D",4,10,40,10,10,"0.004",2)]
        lines=[(1,1,5,4,1,10,10,10),(2,1,5,2,1,10,10,10)]
        self.assertEqual(self.compare(lines,slots,[(5,3,1)]),
                         ([(1,1,5,3,1),(1,1,5,1,2),(1,1,5,2,1),
                           (2,1,5,2,2)],0))

    def test_mixed_overcapacity_and_zero_balance(self):
        slots=[(i,str(i),2,10,20,10,10,"0.002",1) for i in range(1,5)]
        lines=[(1,1,1,5,1,10,10,10)]
        self.assertEqual(self.compare(lines,slots,[(1,1,1),(2,1,1),(1,2,3),(2,3,0)]),
                         ([(1,1,1,3,2),(1,1,1,4,2)],1))

    def test_repeated_sku_with_changed_dimensions(self):
        slots=[(i,str(i),4,10,40,10,10,"0.004",1) for i in range(1,4)]
        self.compare([(1,1,1,2,1,10,10,10),(2,1,1,5,1,20,10,10)],slots,[])

    def test_invalid_capacity_and_duplicate_ids(self):
        slots=[(1,"A",2,10,None,10,10,"0.002",1),
               (2,"B",2,10,20,10,10,"0.002",1)]
        self.compare([(1,1,1,4,1,10,10,10)],slots,[])
        self.compare([(1,1,1,4,1,10,10,10)],slots+[slots[1]],[])
        for planner in (receiving.build_plan,receiving.build_plan_indexed):
            with self.assertRaisesRegex(RuntimeError,"Negative"):
                planner([],slots,[(1,1,-1)])
            with self.assertRaisesRegex(RuntimeError,"outstanding"):
                planner([(1,1,1,0,1,10,10,10)],slots,[])

    def test_seeded_random_exact_parity(self):
        rng=random.Random(20251201)
        for scenario in range(200):
            slots=[(i,f"L{i:03}",rng.choice((1,2,6,10)),rng.choice((5,20)),
                    rng.choice((10,20,40)),rng.choice((10,30)),10,
                    rng.choice(("0.001","0.004","0.012")),rng.choice((1,2,3)))
                    for i in range(1,rng.randrange(3,28))]
            balances=[(rng.randrange(1,8),s[0],rng.randrange(0,5))
                      for s in slots if rng.random()<0.6]
            balances += [(rng.randrange(1,8),s[0],1) for s in slots if rng.random()<0.1]
            lines=[(i,i//3,rng.randrange(1,8),rng.randrange(1,12),
                    rng.choice((1,2,5)),rng.choice((10,20,30)),10,10)
                    for i in range(1,rng.randrange(4,35))]
            rng.shuffle(slots)
            demand={i:rng.randrange(-2,15) for i in range(1,8)}
            for rotation,priority in ((False,None),(True,None),(False,demand),(True,demand)):
                with self.subTest(scenario=scenario,rotation=rotation,priority=priority is not None):
                    self.compare(lines,slots,balances,allow_rotation=rotation,demand_by_product=priority)

    def test_full_scale_capacity_work_reduction(self):
        # Synthetic geometry deliberately contains many interchangeable slots.
        slots=[(i,f"L{i:05}",4,20,20,20,10,"0.004",1) for i in range(1,7601)]
        lines=[(i,i//4,i%250+1,8,Decimal("1"),30,10,10) for i in range(1,151)]
        # Every item is too long in this orientation; the reference scans every empty slot.
        samples={}
        outputs=[]
        for name,planner in (("original",receiving.build_plan),("indexed",receiving.build_plan_indexed)):
            calls=0
            original=receiving.capacity
            def counted(*args,**kwargs):
                nonlocal calls
                calls+=1
                return original(*args,**kwargs)
            with patch.object(receiving,"capacity",new=counted):
                started=perf_counter()
                outputs.append(planner(lines,slots,[],allow_rotation=False))
                samples[name]=(calls,round(perf_counter()-started,4))
        self.assertEqual(outputs[0],outputs[1])
        self.assertEqual(outputs[1],([],1200))
        self.assertEqual(samples["original"][0],1140000)
        self.assertEqual(samples["indexed"][0],1)
        print("RECEIVING_CAPACITY_BENCHMARK",samples,flush=True)

if __name__=="__main__":unittest.main()
