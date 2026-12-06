"""Compile compound arrays and check their C types and flattened variable paths.

python tests/test_compound_arrays.py --compiler /path/iec2c --cc gcc
All files are generated in a temporary directory; no PLC/device access.
"""
import argparse
from pathlib import Path
import subprocess
import shutil
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--compiler', required=True, type=Path)
parser.add_argument('--cc', default='gcc')
parser.add_argument('--library', type=Path, default=ROOT / 'lib')
args, remaining = parser.parse_known_args()
COMPILER = str(args.compiler.resolve())
LIBRARY = args.library.resolve()


class CompoundArrays(unittest.TestCase):
    def compile(self, declarations, variables, body, paths, flags=('-p',)):
        source = declarations + '\nPROGRAM main\nVAR\n' + variables + '\nEND_VAR\n' + body + '''
END_PROGRAM
CONFIGURATION Config0
RESOURCE Res0 ON PLC
TASK task0(INTERVAL := T#10ms, PRIORITY := 0);
PROGRAM instance0 WITH task0 : main;
END_RESOURCE
END_CONFIGURATION
'''
        with tempfile.TemporaryDirectory(prefix='matiec-compound-') as name:
            work = Path(name)
            (work / 'program.st').write_text(source)
            shutil.copytree(LIBRARY, work / 'lib')
            (work / 'c_blocks.h').write_text('/* No native blocks in these fixtures. */\n')
            result = subprocess.run([COMPILER, '-f', '-i', '-l', *flags, '-I', str(LIBRARY), 'program.st'],
                                    cwd=work, capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            csv = (work / 'VARIABLES.csv').read_text()
            lines = csv.split('// Variables')[1].split('// Ticktime')[0].strip().splitlines()
            rows = [line.split(';') for line in lines if line.strip()]
            self.assertTrue(all(len(row) == 8 for row in rows), csv)
            self.assertEqual([int(row[0]) for row in rows], list(range(len(rows))))
            self.assertEqual(len({row[2] for row in rows}), len(rows), csv)
            for path, typ in paths:
                self.assertIn('CONFIG0.RES0.INSTANCE0.' + path + ';' + typ + ';', csv)
            result = subprocess.run([args.cc, '-std=c99', '-fsyntax-only', '-include', 'POUS.h', '-I', str(work / 'lib'), 'POUS.c'],
                                    cwd=work, capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_native_struct_array(self):
        self.compile('TYPE Rec : STRUCT Value : DINT; END_STRUCT; Rows : ARRAY[0..0] OF Rec; END_TYPE',
                     'A : Rows;', 'A[0].Value := 7;', [('A.value.table[0].VALUE', 'DINT')])

    def test_native_multidimensional_and_sibling_arrays(self):
        self.compile('TYPE Rec : STRUCT Value : DINT; Enabled : BOOL; END_STRUCT; '
                     'Rows : ARRAY[-1..1, 2..3] OF Rec; END_TYPE',
                     'A, B : Rows;', 'A[-1,2].Value := 7; B[1,3].Enabled := TRUE;',
                     [(f'{name}.value.table[{i}][{j}].{field}', typ) for name in ['A', 'B']
                      for i in range(3) for j in range(2) for field, typ in [('VALUE', 'DINT'), ('ENABLED', 'BOOL')]])

    def test_nested_struct_fields(self):
        self.compile('TYPE InnerRec : STRUCT Value : DINT; END_STRUCT; '
                     'Rec : STRUCT Inner : InnerRec; Enabled : BOOL; END_STRUCT; '
                     'Rows : ARRAY[0..1] OF Rec; END_TYPE',
                     'A : Rows;', 'A[0].Inner.Value := 7;',
                     [(f'A.value.table[{i}].{field}', typ) for i in range(2)
                      for field, typ in [('INNER.VALUE', 'DINT'), ('ENABLED', 'BOOL')]])

    def test_editor_lowered_fb_array(self):
        self.compile('FUNCTION_BLOCK Rec VAR_INPUT Value : DINT; END_VAR Value := Value; END_FUNCTION_BLOCK\n'
                     'TYPE Rows : ARRAY[0..0] OF Rec; END_TYPE',
                     'A : Rows;', 'A[0].Value := 7;', [('A.value.table[0].VALUE', 'DINT')])

    def test_type_group_dependencies_cross_function_block(self):
        self.compile('TYPE Count : DINT; END_TYPE\n'
                     'FUNCTION_BLOCK Rec VAR_INPUT Value : Count; END_VAR Value := Value; END_FUNCTION_BLOCK\n'
                     'TYPE Rows : ARRAY[0..1] OF Rec; SecondRows : ARRAY[0..0] OF Rec; END_TYPE',
                     'A : Rows;', 'A[1].Value := 7;', [('A.value.table[1].VALUE', 'DINT')])

    def test_ordinary_derived_datatypes(self):
        self.compile('TYPE Mode : (Idle, Active) := Idle; Small : INT(0..10); '
                     'SmallAlias : Small; END_TYPE',
                     'State : Mode; Count : SmallAlias;', 'State := Active; Count := 7;',
                     [('COUNT', 'INT')])

    def test_original_order_without_preparse(self):
        self.compile('FUNCTION_BLOCK Rec VAR_INPUT Value : DINT; END_VAR Value := Value; END_FUNCTION_BLOCK\n'
                     'TYPE Rows : ARRAY[0..0] OF Rec; END_TYPE',
                     'A : Rows;', 'A[0].Value := 7;', [('A.value.table[0].VALUE', 'DINT')], flags=())


if __name__ == '__main__':
    unittest.main(argv=[__file__, *remaining])
