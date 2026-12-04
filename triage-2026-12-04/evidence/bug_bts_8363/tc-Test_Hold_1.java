import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import common.TestDbInfo;
import cubrid.jdbc.driver.CUBRIDConnection;

public class Test_Hold_1 implements Runnable{
	
	int threadIndex;
	
	public Test_Hold_1(int threadIndex) {
		this.threadIndex = threadIndex;
	}
	
	@Override
	public void run() {
	
		try {
			Connection con = getConnection();
			con.setAutoCommit(false);

			Statement stmt = con.createStatement(ResultSet.FETCH_FORWARD,ResultSet.CONCUR_READ_ONLY,ResultSet.HOLD_CURSORS_OVER_COMMIT);
			String sql = "SELECT t1.* FROM t1 ORDER BY t1.a desc LIMIT "+ threadIndex*1000 + ",1000" ;
			
			ResultSet rs =  stmt.executeQuery(sql);
			
			int col_a,col_b,col_c;
			String col_d,col_e,col_f;	
			
			
			int i=200;
			while (i-->0 && rs.next()) {
				col_a=rs.getInt(1);
				col_b=rs.getInt(2);
				col_c=rs.getInt(3);
				col_d=rs.getString(4).trim();
				col_e=rs.getString(5).trim();
				col_f=rs.getString(6).trim();
				if (col_a % 100 == 0){
					System.out.println(col_a + ","+col_b + ","+col_c + ","+col_d + ","+col_e + ","+col_f + ",");
				}
			}
			
			con.commit();
			Thread.sleep(5000);
			
			while (rs.next()) {		
				col_a=rs.getInt(1);
				col_b=rs.getInt(2);
				col_c=rs.getInt(3);
				col_d=rs.getString(4).trim();
				col_e=rs.getString(5).trim();
				col_f=rs.getString(6).trim();
				if (col_a % 100 == 0){
					System.out.println(col_a + ","+col_b + ","+col_c + ","+col_d + ","+col_e + ","+col_f + ",");
				}
			}
			System.out.println(getClass().getName() + " is ended ");
			rs.close();
			stmt.close();
			con.close();
		}catch(Exception e){
			e.printStackTrace();
		}
	

	}
	
	private static Connection getConnection() throws SQLException {
		TestDbInfo info = TestDbInfo.call("shell_config.xml");
		info.dbname = "bug_bts_8363";
		Connection conn = (CUBRIDConnection)(info.getConnection());    
	
		return conn;
	}
	
	public static void main(String[] args) {
		String driver = null;
		try {
			driver = "cubrid.jdbc.driver.CUBRIDDriver";
			Class.forName(driver);
			init();
			initError();
		} catch (Exception e) {
			//throw new RuntimeException(e);
		}
		
		
		Thread thread;
		for(int i=0;i<1;i++){
			thread = new Thread(new Test_Hold_1(i));
			thread.start();
		}
		System.out.println("started");
	}
	
	public static void init() {
		Connection conn;
		
		Statement stmt;
		try{
			conn = getConnection();
		}catch(Exception e) {
			throw new RuntimeException(e);
		}
		
		
		try {
			stmt = conn.createStatement();
		} catch (SQLException e1) {
			try{
				conn.close();
			} catch(Exception e2) {}
			throw new RuntimeException(e1);
		}
		String drop = "drop if exists t1;";
		String create = "create table t1 (a int primary key, b int, c int, d char(10),e char(100),f char(500),index i_t1_b(b)) ;";		
		String insert1 = "insert into t1 select rownum,rownum, rownum, rownum||'', rownum||'', rownum||'' from db_class a,db_class b,db_class c limit 10000;";
	
		try{
			stmt.execute(drop);
		}catch(Exception e) {			
			e.printStackTrace();
		}
		try{
			stmt.execute(create);
			stmt.execute(insert1);
		}catch(Exception e) {
			e.printStackTrace();
		}
	
         }

	public static void initError() {
		Connection conn;
		
		Statement stmt;
		try{
			conn = getConnection();
		}catch(Exception e) {
			throw new RuntimeException(e);
		}
		
		
		try {
			stmt = conn.createStatement();
		} catch (SQLException e1) {
			try{
				conn.close();
			} catch(Exception e2) {}
			throw new RuntimeException(e1);
		}
		String insert2 = "insert into t1 select rownum,rownum, rownum, rownum||'', rownum||'', rownum||'' from db_class a,db_class b,db_class c limit 10000;";
	
		
		try{
			stmt.execute(insert2);
		}catch(Exception e) {
		//	e.printStackTrace();
		}
         }
}
