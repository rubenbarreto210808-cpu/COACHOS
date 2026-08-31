# CoachOS — Demo con Supabase

## 1. Crear base de datos
1. Crea un proyecto en Supabase.
2. Abre **SQL Editor** y ejecuta `supabase/schema.sql` completo.
3. En Authentication > Providers > Email, para una demo, desactiva temporalmente **Confirm email**.

## 2. Configurar la app
Abre `app.js` y sustituye:
- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`

Son claves públicas del proyecto. **Nunca pongas la service_role key en el frontend.**

## 3. Primer administrador
Después de crear una cuenta normal, ejecuta en SQL Editor:
`update public.profiles set role='admin' where email='TU_EMAIL';`

## 4. Códigos de prueba
El SQL crea estos códigos:
- ADMIN-DEMO-001 (admin)
- TRAINER-DEMO-001 (trainer)
- TRAINER-DEMO-002 (trainer)
- CLIENT-DEMO-001 (client)
- CLIENT-DEMO-002 (client)

Para nuevos usuarios, el administrador puede generar códigos desde el panel.

## 5. Despliegue en Vercel
Sube la carpeta a Vercel como proyecto estático. No necesitas Node ni build command.

### Qué ya funciona
- Registro/login individual con Supabase Auth.
- Códigos únicos ligados a cuentas y roles.
- Consumo de código al registrarse.
- Panel según rol.
- Clientes y entrenadores.
- Solicitudes de conexión cliente-entrenador.
- Programas de entrenamiento.
- Mensajería básica.
- Pagos registrados como demo.
- Panel admin y generación de códigos.
- RLS en la base de datos.

### Nota
Los pagos son de demostración: todavía no cobra dinero real. Para producción se conecta Stripe/otro procesador mediante Edge Functions/webhooks, nunca exponiendo secretos en el navegador.
