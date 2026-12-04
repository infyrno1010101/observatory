"""Small fail-closed checks shared by CI and pipeline regression tests."""
from release_package import version


def metadata(root, ref_type, ref_name):
    v = version(root)
    if ref_type == 'tag' and ref_name != 'v' + v:
        raise ValueError('Tag must equal v' + v)
    return {'version': v, 'image': f'Observatory-{v}-x86_64.AppImage'}


def validate_smoke(report):
    if report['errors'] or report['samples'] <= 0:
        raise ValueError('Theme smoke test failed: ' + str(report))
    if report['graphics_api'] != 'GraphicsApi.Software':
        raise ValueError('Expected software renderer: ' + str(report))
