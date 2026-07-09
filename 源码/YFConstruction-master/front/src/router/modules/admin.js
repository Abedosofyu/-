/** 系统管理路由 */
import Layout from '@/views/layout/AdminLayout'

const layout = function(meta = {}, path = '/manage', requiresAuth = true) {
  return {
    path: path,
    component: Layout,
    meta: {
      requiresAuth: requiresAuth,
      ...meta
    }
  }
}

export default [
  {
    ...layout({
      permissions: ['manage', 'users', 'read']
    }),
    children: [{
      name: 'employee-dep',
      path: 'employee-dep', // 员工与部门管理
      component: () => import('@/views/admin/employeeDep'),
      meta: {
        title: '员工与部门管理',
        icon: 's-seas'
      }
    }]
  },
  {
    ...layout({
      permissions: ['manage', 'permission'],
      title: '角色权限管理',
      icon: 'user'
    }, '/manage/role-auth'),
    alwaysShow: true,
    name: 'manage-role-auth',
    children: [{
      name: 'role-auth',
      path: 'role-auth/:pid/:title',
      hidden: true,
      component: () => import('@/views/admin/roleAuth/index'),
      meta: {}
    }]
  },
  {
    ...layout({
      permissions: ['highway', 'highwayIntegration']
    }),
    children: [{
      name: 'system-aibox-integration',
      path: 'aibox-integration',
      component: () => import('@/views/build/integration/index'),
      meta: {
        title: 'AIBOX接入设置',
        icon: 'setting'
      }
    }]
  },
  {
    ...layout({
      permissions: ['highway', 'highwayHomeManage']
    }),
    children: [{
      name: 'system-highway-home',
      path: 'highway-home',
      component: () => import('@/views/build/homeconfig/index'),
      meta: {
        title: '首页大屏设置',
        icon: 'manage'
      }
    }]
  }
]
