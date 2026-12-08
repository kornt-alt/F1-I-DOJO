import { createBrowserRouter, Navigate } from 'react-router';
import { GpioPage } from './pages/GpioPage';

// แอปนี้มีหน้าเดียว: /gpio = เช็คสัญญาณ GPIO ของ Pi · / พาไป /gpio
const routeConfig = [
  { path: '/', element: <Navigate to="/gpio" replace /> },
  { path: '/gpio', Component: GpioPage },
  { path: '*', element: <Navigate to="/gpio" replace /> },
];

export const router = createBrowserRouter(routeConfig, {
  basename: '/I-DOJO',
});
