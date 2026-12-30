package Control;

import java.io.IOException;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.logging.Level;
import java.util.logging.Logger;

import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

import Model.Database;

/**
 * Endpoint di health check usato da Docker (HEALTHCHECK)
 * Verifica che l'applicazione risponda e che il database sia raggiungibile:
 * 200 se tutto funziona, 503 se il DB non risponde. I dettagli dell'errore vanno solo nel log.
 */
@WebServlet("/health")
public class HealthControl extends HttpServlet {

    private static final long serialVersionUID = 1L;
    private static final Logger LOGGER = Logger.getLogger(HealthControl.class.getName());
    private static final int QUERY_TIMEOUT_SECONDS = 2;

    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response) throws IOException {
        boolean dbUp = isDatabaseUp();

        response.setStatus(dbUp ? HttpServletResponse.SC_OK : HttpServletResponse.SC_SERVICE_UNAVAILABLE);
        response.setContentType("application/json");
        response.setCharacterEncoding("UTF-8");
        response.setHeader("Cache-Control", "no-store");
        response.getWriter().write(dbUp
                ? "{\"status\":\"UP\",\"db\":\"UP\"}"
                : "{\"status\":\"DOWN\",\"db\":\"DOWN\"}");
    }

    private boolean isDatabaseUp() {
        try (Connection con = Database.getConnection();
             Statement st = con.createStatement()) {
            st.setQueryTimeout(QUERY_TIMEOUT_SECONDS);
            st.execute("SELECT 1");
            return true;
        } catch (SQLException e) {
            LOGGER.log(Level.WARNING, "Health check: database non raggiungibile", e);
            return false;
        }
    }
}
