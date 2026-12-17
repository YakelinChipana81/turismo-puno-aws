package pe.edu.unaj.turismo.puno;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.PrintWriter;
import java.nio.charset.StandardCharsets;

import javax.portlet.GenericPortlet;
import javax.portlet.Portlet;
import javax.portlet.PortletException;
import javax.portlet.RenderRequest;
import javax.portlet.RenderResponse;

import org.osgi.service.component.annotations.Component;

/**
 * Portlet de Liferay que muestra el portal turistico de Puno
 * y el asistente (chat + voz) conectado al flujo de n8n.
 *
 * La vista esta en src/main/resources/puno/vista.html.
 * La URL del webhook de n8n se configura con el init-param "chat-url".
 */
@Component(
    immediate = true,
    service = Portlet.class,
    property = {
        "com.liferay.portlet.display-category=category.sample",
        "com.liferay.portlet.instanceable=false",
        "com.liferay.portlet.css-class-wrapper=puno-turismo-portlet",
        "javax.portlet.display-name=Turismo Puno",
        "javax.portlet.name=pe_edu_unaj_turismo_puno_PunoTurismoPortlet",
        "javax.portlet.init-param.chat-url=/webhook/puno-chat",
        "javax.portlet.security-role-ref=power-user,user,guest",
        "javax.portlet.version=3.0"
    }
)
public class PunoTurismoPortlet extends GenericPortlet {

    private static final String VISTA = "/puno/vista.html";
    private static final String CHAT_URL_DEFECTO = "/webhook/puno-chat";

    private volatile String plantilla;

    @Override
    protected void doView(RenderRequest request, RenderResponse response)
            throws PortletException, IOException {

        String chatUrl = getInitParameter("chat-url");
        if (chatUrl == null || chatUrl.trim().isEmpty()) {
            chatUrl = CHAT_URL_DEFECTO;
        }

        String html = cargarPlantilla()
                .replace("__CHAT_URL__", chatUrl)
                .replace("__NS__", response.getNamespace())
                .replace("__USUARIO_JSON__", usuarioJson(request));

        response.setContentType("text/html;charset=UTF-8");
        PrintWriter out = response.getWriter();
        out.write(html);
    }

    /**
     * Datos del usuario que inició sesión en Liferay, como JSON para la vista.
     * Se leen del ThemeDisplay por reflexión para no depender de la API interna de Liferay.
     */
    private String usuarioJson(RenderRequest request) {
        String nombre = "";
        String email = "";
        boolean logueado = false;
        try {
            Object td = request.getAttribute("LIFERAY_SHARED_THEME_DISPLAY");
            if (td != null) {
                logueado = Boolean.TRUE.equals(td.getClass().getMethod("isSignedIn").invoke(td));
                if (logueado) {
                    Object user = td.getClass().getMethod("getUser").invoke(td);
                    nombre = String.valueOf(user.getClass().getMethod("getFullName").invoke(user));
                    email = String.valueOf(user.getClass().getMethod("getEmailAddress").invoke(user));
                }
            }
        } catch (ReflectiveOperationException | RuntimeException e) {
            logueado = false;
        }
        return "{\"logueado\":" + logueado + ",\"nombre\":\"" + jsonTexto(nombre)
                + "\",\"email\":\"" + jsonTexto(email) + "\"}";
    }

    private static String jsonTexto(String s) {
        StringBuilder sb = new StringBuilder();
        for (char c : s.toCharArray()) {
            if (c == '"' || c == '\\') sb.append('\\').append(c);
            else if (c == '<' || c == '>' || c == '&' || c < 0x20) sb.append(String.format("\\u%04x", (int) c));
            else sb.append(c);
        }
        return sb.toString();
    }

    private String cargarPlantilla() throws PortletException {
        String local = plantilla;
        if (local != null) {
            return local;
        }
        try (InputStream in = PunoTurismoPortlet.class.getResourceAsStream(VISTA)) {
            if (in == null) {
                throw new PortletException("No se encontro la vista " + VISTA);
            }
            ByteArrayOutputStream buffer = new ByteArrayOutputStream();
            byte[] bloque = new byte[8192];
            int leidos;
            while ((leidos = in.read(bloque)) != -1) {
                buffer.write(bloque, 0, leidos);
            }
            local = new String(buffer.toByteArray(), StandardCharsets.UTF_8);
            plantilla = local;
            return local;
        } catch (IOException e) {
            throw new PortletException("Error leyendo la vista " + VISTA, e);
        }
    }
}
